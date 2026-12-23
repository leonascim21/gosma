import DuelCore
import SlimeKit
import SwiftUI

/// The arena. When the duel ends the slimes stay where they are and the result is told around them.
struct DuelView: View {
    let match: Match
    @State private var director = ReplayDirector()
    @State private var isConfirmingForfeit = false
    /// The duel ended on this screen, and the player has yet to see it.
    @State private var isResultNew = false
    @Environment(AppModel.self) private var model
    @Environment(Feedback.self) private var feedback
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.dynamicTypeSize) private var typeSize

    /// Waits for the attack on stage: a sync can end the duel in the middle of one.
    private var result: MatchResult? { director.isActing ? nil : match.result }

    var body: some View {
        NavigationStack {
            ActionScreen {
                VStack(spacing: 0) {
                    Group {
                        if let result {
                            ResultHeader(match: match, result: result)
                        } else {
                            ArenaHeader(match: match, health: { director.health(of: $0, in: match) })
                        }
                    }
                    .padding(.horizontal, Space.margin)
                    .transition(.handover)
                    Spacer(minLength: 0)
                    stage
                    // Below the log they would be a screen away from the slimes.
                    if typeSize.isAccessibilitySize, isPracticing {
                        PracticeControls(match: match)
                            .padding(.horizontal, Space.margin)
                            .padding(.top, 12)
                    }
                    Group {
                        if result != nil {
                            ResultStats(match: match)
                        } else {
                            ArenaLog(match: match)
                        }
                    }
                    .padding(.horizontal, Space.margin)
                    .padding(.vertical, 20)
                    .transition(.handover)
                    Spacer(minLength: 0)
                }
            } actions: {
                if result != nil {
                    ResultActions(match: match)
                } else if !typeSize.isAccessibilitySize, isPracticing {
                    PracticeControls(match: match)
                }
            }
            .background(.white)
            .navigationTitle(match.isPractice ? "Practice" : "Duel")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { toolbarItems }
        }
        .animation(.settle, value: result)
        .task(id: cue) { await playNext() }
        .onChange(of: result) {
            isResultNew = true
            announce()
        }
        // A rival can give up while a sheet covers all this.
        .onChange(of: scenePhase) { announce() }
    }

    private var isPracticing: Bool { match.isPractice && result == nil }

    // MARK: Stage

    private var stage: some View {
        SlimeArenaView(
            left: fighter(match.side),
            right: fighter(match.side.opponent),
            attack: director.attack,
            onImpact: { director.land($0, in: match) },
            onFinished: finish
        )
        .containerRelativeFrame(.vertical) { height, _ in max(280, height * 0.42) }
        .overlay {
            if result == nil, let step = director.landedStep, let victim = match.duel[step.victim] {
                DamageNumber(
                    damage: step.damage, color: victim.look.color.onWhite,
                    edge: step.victim == match.side ? .leading : .trailing
                )
                    .id(step.id)
                    .transition(.identity)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(match.me.name) versus \(match.rival?.name ?? "your rival")")
    }

    private func fighter(_ side: Side) -> ArenaFighter {
        let look = match.duel[side]?.look ?? SlimeLook()
        if let result {
            let hasWon = result == (side == match.side ? .won : .lost)
            return ArenaFighter(look: look, mood: hasWon ? .victorious : .knockedOut, vitality: hasWon ? vitality(side) : 0)
        }
        let vitality = vitality(side)
        let mood: SlimeMood = vitality == 0 ? .knockedOut : vitality <= 0.3 ? .worried : .idle
        return ArenaFighter(look: look, mood: mood, vitality: vitality)
    }

    private func vitality(_ side: Side) -> Double {
        Double(director.health(of: side, in: match)) / Double(match.rules.maxHealth)
    }

    // MARK: Replay

    /// Everything the next attack waits for, so that any of it changing looks again.
    private struct Cue: Hashable {
        /// The whole step: a sync can change what it does without changing which one it is.
        let next: BattleReplay.Step?
        let isWatching: Bool
        let isStageFree: Bool
    }

    private var cue: Cue {
        Cue(
            next: match.pendingSteps.first,
            isWatching: scenePhase == .active && !model.isCatchingUp,
            isStageFree: !director.isActing
        )
    }

    private func playNext() async {
        let cue = cue
        guard cue.isWatching, cue.isStageFree, let step = cue.next else { return }
        feedback.prepare()
        // A beat to take in who's who before anyone jumps.
        try? await Task.sleep(for: .milliseconds(match.isPractice ? 80 : 600))
        guard !Task.isCancelled else { return }
        director.play(step, in: match)
    }

    private func finish(_ attack: ArenaAttack) {
        Task {
            // Let the puddle settle before announcing the winner.
            if attack.isKnockout { try? await Task.sleep(for: .milliseconds(700)) }
            if let step = director.finish(attack) { model.markSeen(step) }
        }
    }

    /// Only for a result the player sees arrive, in practice too. Not on opening a finished duel, nor for
    /// whoever just gave up.
    private func announce() {
        guard isResultNew, let result, scenePhase == .active, match.me.forfeitedAt == nil else { return }
        isResultNew = false
        switch result {
        case .won: feedback.play(.win)
        case .lost: feedback.play(.loss)
        case .draw: feedback.play(.draw)
        }
    }

    // MARK: Toolbar

    @ToolbarContentBuilder private var toolbarItems: some ToolbarContent {
        if isPracticing {
            ToolbarItem(placement: .cancellationAction) {
                TapButton("Leave practice", systemImage: "xmark", effect: .close) { model.leaveMatch() }
            }
        }
        if match.isPractice || result != nil {
            ToolbarItem(placement: .topBarTrailing) { FeedbackMenu() }
        } else {
            ToolbarItem(placement: .topBarTrailing) {
                Menu("Options", systemImage: "ellipsis") {
                    Button("Edit slime", systemImage: "paintbrush") {
                        feedback.play(.click)
                        model.sheet = .editor
                    }
                    Button("Set up Shortcuts", systemImage: "square.2.layers.3d") {
                        feedback.play(.click)
                        model.sheet = .shortcuts
                    }
                    Section { FeedbackSwitches() }
                    Button("Give up", systemImage: "flag", role: .destructive) {
                        feedback.play(.click)
                        isConfirmingForfeit = true
                    }
                }
                .confirmationDialog("Give up this duel?", isPresented: $isConfirmingForfeit, titleVisibility: .visible) {
                    Button("Give up", role: .destructive) {
                        feedback.play(.click)
                        model.forfeit()
                    }
                    Button("Keep dueling", role: .cancel) { feedback.play(.close) }
                } message: {
                    Text("\(match.rival?.name ?? "Your rival") wins, and you can’t undo it.")
                }
            }
        }
    }
}
