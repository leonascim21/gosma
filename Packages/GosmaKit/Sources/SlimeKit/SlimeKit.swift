import DuelCore
import SwiftUI

public enum SlimeMood: Hashable, Sendable, CaseIterable {
    case idle, happy, attacking, hurt, worried, knockedOut, victorious
}

/// A living slime. Reserves room above the head for the tallest hat, so changing accessories
/// never changes its size.
public struct SlimeView: View {
    private let look: SlimeLook
    private let mood: SlimeMood
    private let vitality: Double
    private let isInteractive: Bool

    /// Goo pulled by a finger may leave the view's bounds by this much before being cut.
    private static let spill = 28.0

    @State private var simulation = SlimeSimulation()
    @State private var isVisible = true
    @GestureState private var isTouching = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase

    /// - vitality: 0...1, share of health left.
    public init(look: SlimeLook, mood: SlimeMood = .idle, vitality: Double = 1, isInteractive: Bool = true) {
        self.look = look
        self.mood = mood
        self.vitality = vitality
        self.isInteractive = isInteractive
    }

    public var body: some View {
        let spill = isInteractive ? Self.spill : 0
        TimelineView(.animation(minimumInterval: isInteractive ? 1.0 / 60 : 1.0 / 30, paused: isPaused)) { timeline in
            let slime = simulation.tick(to: timeline.date, look: look, mood: mood, vitality: vitality, isCalm: reduceMotion)
            Canvas { context, size in
                var context = context
                context.translateBy(x: spill, y: spill)
                SlimeStage.enter(&context, size: CGSize(width: size.width - spill * 2, height: size.height - spill * 2))
                SlimePainter(slime).draw(in: context)
            }
            .padding(-spill)
            .allowsHitTesting(false)
        }
        .contentShape(.rect)
        .onGeometryChange(for: CGSize.self, of: \.size) { simulation.size = $0 }
        .simultaneousGesture(touch, isEnabled: isInteractive)
        .onChange(of: isTouching) { _, isTouching in
            // Also covers a scroll view taking the touch away, which never reaches `onEnded`.
            if !isTouching { simulation.endTouch() }
        }
        .onAppear { isVisible = true }
        .onDisappear { isVisible = false }
        .onScrollVisibilityChange(threshold: 0.01) { isVisible = $0 }
        .accessibilityElement()
        .accessibilityLabel(look.spoken(mood: mood, vitality: vitality))
        .accessibilityAddTraits(.isImage)
    }

    private var isPaused: Bool { !isVisible || scenePhase != .active }

    private var touch: some Gesture {
        DragGesture(minimumDistance: 0)
            .updating($isTouching) { _, isTouching, _ in isTouching = true }
            .onChanged { simulation.drag(from: $0.startLocation, by: $0.translation, at: $0.time) }
            .onEnded { simulation.finishTouch(translation: $0.translation, at: $0.time) }
    }
}
