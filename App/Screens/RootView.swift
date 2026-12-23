import DuelCore
import SwiftUI

struct RootView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        @Bindable var model = model
        ZStack {
            Color.white.ignoresSafeArea()
            screen
                // Behind a sheet nobody sees the slimes move, or a hit being acted out.
                .environment(\.scenePhase, model.sheet == nil ? scenePhase : .inactive)
                .transition(.opacity)
        }
        .animation(.settle, value: model.match?.duel.id)
        .animation(.settle, value: model.match?.rival == nil)
        .animation(.settle, value: model.profile == nil)
        .sheet(item: $model.sheet, content: sheet)
        .onOpenURL { model.open($0) }
        .task(id: scenePhase) {
            if scenePhase == .active { await model.stayInSync() }
        }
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
        case .editor:
            NavigationStack {
                SlimeEditorView(title: "Your slime", actionTitle: "Save", profile: model.profile) { name, look in
                    model.saveProfile(name: name, look: look)
                    model.sheet = nil
                }
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("Close", systemImage: "xmark") { model.sheet = nil }
                    }
                }
            }
        }
    }
}
