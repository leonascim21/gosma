import DuelCore
import SwiftUI

public struct ArenaFighter: Hashable, Sendable {
    public var look: SlimeLook
    public var mood: SlimeMood
    public var vitality: Double
    public init(look: SlimeLook, mood: SlimeMood = .idle, vitality: Double = 1) {
        self.look = look
        self.mood = mood
        self.vitality = vitality
    }
}

public enum ArenaSide: Hashable, Sendable { case left, right }

/// One attack to act out: the attacker jumps on the other slime, which bursts into goo.
public struct ArenaAttack: Hashable, Identifiable, Sendable {
    public let id: String
    public var attacker: ArenaSide
    public var isKnockout: Bool
    public init(id: String, attacker: ArenaSide, isKnockout: Bool) {
        self.id = id
        self.attacker = attacker
        self.isKnockout = isKnockout
    }
}

/// Both slimes face to face. Setting a new `attack` plays it once: `onImpact` fires on the frame
/// of contact (update health then), `onFinished` when the attacker is back in place.
///
/// Between attacks the slimes can be poked and pulled. Touches never reach a fight. Whatever they do
/// is also reported to the `slimeListener` in the environment.
///
/// Attacks set while another plays wait their turn. If the view goes away mid-attack, the
/// callbacks still owed are delivered right then, so health never gets stuck on a missed frame.
public struct SlimeArenaView: View {
    private let left: ArenaFighter, right: ArenaFighter, attack: ArenaAttack?
    private let onImpact: (ArenaAttack) -> Void, onFinished: (ArenaAttack) -> Void

    @State private var simulation = ArenaSimulation()
    @State private var isVisible = true
    /// Slimes that only breathe look the same at half the frames, which is easier on the battery.
    @State private var isLively = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.slimeListener) private var listener

    public init(
        left: ArenaFighter, right: ArenaFighter, attack: ArenaAttack?,
        onImpact: @escaping (ArenaAttack) -> Void = { _ in }, onFinished: @escaping (ArenaAttack) -> Void = { _ in }
    ) {
        self.left = left; self.right = right; self.attack = attack
        self.onImpact = onImpact; self.onFinished = onFinished
    }

    public var body: some View {
        // Without an interval, frame dates come unevenly spaced and the motion stutters.
        TimelineView(.animation(minimumInterval: isLively ? 1.0 / 60 : 1.0 / 30, paused: !isVisible || scenePhase != .active)) { timeline in
            let frame = simulation.tick(to: timeline.date, left: left, right: right, attack: attack, isCalm: reduceMotion)
            Canvas { context, size in frame.scene.draw(in: context, size: size) }
                // Callbacks may change the caller's state, which isn't allowed while rendering.
                .onChange(of: frame.eventCount, initial: true) { deliver(simulation.takeEvents()) }
                .onChange(of: frame.scene.isLively, initial: true) { _, isLively in self.isLively = isLively }
        }
        .modifier(SlimeTouch(simulation))
        .onAppear { isVisible = true }
        .onDisappear {
            isVisible = false
            deliver(simulation.flush())
        }
        .accessibilityElement()
        .accessibilityLabel("Arena. \(left.look.spoken(mood: left.mood, vitality: left.vitality)) versus \(right.look.spoken(mood: right.mood, vitality: right.vitality))")
        .accessibilityAddTraits(.isImage)
    }

    private func deliver(_ events: [ArenaEvent]) {
        for event in events {
            switch event {
            case .impact(let attack): onImpact(attack)
            case .finished(let attack): onFinished(attack)
            case .cue(let cue): listener?.hear(cue)
            }
        }
    }
}

/// Keeps the scene alive between frames. Not observable, for the same reason as `SlimeSimulation`.
final class ArenaSimulation: TouchableSlimes {
    var size = CGSize.zero
    var touch: Touch?
    private var scene: ArenaScene?
    private var clock = FrameClock()
    private var pending: [ArenaEvent] = []
    private var eventCount = 0

    func tick(
        to date: Date, left: ArenaFighter, right: ArenaFighter, attack: ArenaAttack?, isCalm: Bool
    ) -> (scene: ArenaScene, eventCount: Int) {
        var current = scene.take() ?? ArenaScene(left: left, right: right)
        current.isCalm = isCalm
        current.update(left: left, right: right, attack: attack)
        let events = current.advance(by: clock.elapsed(until: date))
        pending += events
        eventCount += events.count
        scene = current
        return (current, eventCount)
    }

    func takeEvents() -> [ArenaEvent] {
        defer { pending = [] }
        return pending
    }

    /// What is still owed when nobody is watching anymore, which leaves out the cues.
    func flush() -> [ArenaEvent] {
        let owed = takeEvents().filter { if case .cue = $0 { false } else { true } }
        return owed + (scene?.flush() ?? [])
    }

    // MARK: Touch

    func grab(at point: CGPoint) { scene?.grab(at: point, in: size) }

    func pull(by translation: CGSize) { scene?.pull(by: translation, in: size) }

    var stretch: Double? { scene?.stretch }

    func poke() { scene?.poke() }

    func release() { scene?.release() }
}
