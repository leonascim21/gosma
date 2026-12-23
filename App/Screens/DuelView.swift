import DuelCore
import SlimeKit
import SwiftUI

/// The arena. When the duel ends the slimes stay where they are and the result is told around them.
struct DuelView: View {
    let match: Match
    @State private var director = ReplayDirector()
    @State private var isConfirmingForfeit = false
    @Environment(AppModel.self) private var model
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        NavigationStack {
            ActionScreen {
                VStack(spacing: 0) {
                    Group {
                        if let result = match.result {
                            ResultHeader(match: match, result: result)
                        } else {
                            ArenaHeader(match: match, health: { director.health(of: $0, in: match) })
                        }
                    }
                    .padding(.horizontal, Space.margin)
                    .transition(.handover)
                    Spacer(minLength: 0)
                    stage
                    Group {
                        if match.result != nil {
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
                if match.result != nil {
                    ResultActions(match: match)
                } else if match.isPractice {
                    PracticeControls(match: match)
                }
            }
            .background(.white)
            .navigationTitle(match.isPractice ? "Practice" : "Duel")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { menu }
        }
        .animation(.settle, value: match.result)
        .task(id: cue) { await playNext() }
    }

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
            if match.result == nil, let step = director.landedStep, let victim = match.duel[step.victim] {
                DamageNumber(
                    damage: step.damage, color: victim.look.color.deep.mix(with: .ink, by: 0.4),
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
        if let result = match.result {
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

    private struct Cue: Hashable {
        let next: String?
        let isWatching: Bool
    }

    private var cue: Cue {
        Cue(next: match.pendingSteps.first?.id, isWatching: scenePhase == .active && !model.isCatchingUp)
    }

    private func playNext() async {
        guard cue.isWatching, director.attack == nil, let step = match.pendingSteps.first else { return }
        // A beat to take in who's who before anyone jumps.
        try? await Task.sleep(for: .milliseconds(match.isPractice ? 80 : 600))
        guard !Task.isCancelled else { return }
        director.play(step, in: match)
    }

    private func finish(_ attack: ArenaAttack) {
        Task {
            // Let the puddle settle before announcing the winner.
            if attack.isKnockout { try? await Task.sleep(for: .milliseconds(700)) }
            if let step = director.finish() { model.markSeen(step) }
        }
    }

    // MARK: Menu

    @ToolbarContentBuilder private var menu: some ToolbarContent {
        if match.result == nil {
            ToolbarItem(placement: .topBarTrailing) {
                Menu("Options", systemImage: "ellipsis") {
                    Button("Edit slime", systemImage: "paintbrush") { model.sheet = .editor }
                    if !match.isPractice {
                        Button("Set up Shortcuts", systemImage: "square.2.layers.3d") { model.sheet = .shortcuts }
                    }
                    if match.isPractice {
                        Button("Leave practice", systemImage: "xmark") { model.leaveMatch() }
                    } else {
                        Button("Give up", systemImage: "flag", role: .destructive) { isConfirmingForfeit = true }
                    }
                }
                .confirmationDialog("Give up this duel?", isPresented: $isConfirmingForfeit, titleVisibility: .visible) {
                    Button("Give up", role: .destructive) { model.forfeit() }
                    Button("Keep dueling", role: .cancel) {}
                } message: {
                    Text("\(match.rival?.name ?? "Your rival") wins, and you can’t undo it.")
                }
            }
        }
    }
}
