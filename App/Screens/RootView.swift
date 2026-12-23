import DuelCore
import SwiftUI

struct RootView: View {
    @Environment(AppModel.self) private var model
    @Environment(Feedback.self) private var feedback
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityVoiceOverEnabled) private var isVoiceOverOn

    var body: some View {
        @Bindable var model = model
        ZStack {
            Color.white.ignoresSafeArea()
            screen
                // Behind a sheet nobody sees the slimes move, or a hit being acted out.
                .environment(\.scenePhase, model.sheet == nil && model.knock == nil ? scenePhase : .inactive)
                .transition(.opacity)
                .accessibilityHidden(model.knock != nil)
            if let knock = model.knock, let match = model.match {
                PauseView(match: match, knock: knock)
                    .id(knock)
                    .transition(.opacity)
            }
        }
        .animation(.settle, value: model.match?.duel.id)
        .animation(.settle, value: model.match?.rival == nil)
        .animation(.settle, value: model.profile == nil)
        .animation(.settle, value: model.knock)
        .sheet(item: $model.sheet, content: sheet)
        .onChange(of: duelOn) {
            // A rival can accept and give up between two syncs. Then there is nothing to begin.
            if duelOn != nil { feedback.play(model.match?.result == nil ? .start : .win) }
        }
        .onChange(of: music, initial: true) { feedback.music = music }
        .onChange(of: isVoiceOverOn) { feedback.updateMusic() }
        .onOpenURL { model.open($0) }
        .task(id: scenePhase) {
            switch scenePhase {
            case .active:
                model.answerDoor()
                await model.stayInSync()
            case .background:
                model.knock = nil // They went in, or gave up.
            default:
                break
            }
        }
    }

    /// The duel both players are in. Changes when the rival accepts, or when this player joins theirs.
    private var duelOn: String? {
        guard let match = model.match, !match.isPractice, match.rival != nil else { return nil }
        return match.duel.id
    }

    /// None on the pause screen: a quiet moment, and maybe in public.
    private var music: Music {
        guard scenePhase == .active, model.knock == nil else { return .silent }
        guard let match = model.match, match.rival != nil, match.result == nil else { return .calm }
        return .duel
    }

    @ViewBuilder private var screen: some View {
        if let profile = model.profile {
            if let match = model.match {
                if match.rival == nil {
                    WaitingView(match: match)
                } else {
                    DuelView(match: match).id(match.duel.id)
                }
            } else {
                HomeView(profile: profile)
            }
        } else {
            NavigationStack {
                SlimeEditorView(title: "Make your slime", actionTitle: "Get started", profile: nil, onSave: model.saveProfile)
            }
        }
    }

    @ViewBuilder private func sheet(_ sheet: AppSheet) -> some View {
        switch sheet {
        case .setup(let rules):
            DuelSetupView(rules: rules)
        case .join(let code):
            JoinView(code: code)
        case .shortcuts:
            ShortcutsGuideView()
        case .editor:
            NavigationStack {
                SlimeEditorView(title: "Your slime", actionTitle: "Save", profile: model.profile) { name, look in
                    model.saveProfile(name: name, look: look)
                    model.sheet = nil
                }
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        TapButton("Close", systemImage: "xmark", effect: .close) { model.sheet = nil }
                    }
                }
            }
        }
    }
}
