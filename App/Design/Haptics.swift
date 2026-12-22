import UIKit

/// Fired by hand, on the frame of contact, rather than through a state change a frame later.
@MainActor
final class Haptics {
    private let heavy = UIImpactFeedbackGenerator(style: .heavy)
    private let soft = UIImpactFeedbackGenerator(style: .soft)

    func prepare() {
        heavy.prepare()
        soft.prepare()
    }

    func hit() { heavy.impactOccurred() }

    /// One big thud, then the goo landing.
    func knockout() {
        heavy.impactOccurred(intensity: 1)
        Task {
            for (delay, intensity) in [(90, 1.0), (110, 0.8), (150, 0.55), (190, 0.35)] {
                try? await Task.sleep(for: .milliseconds(delay))
                soft.impactOccurred(intensity: intensity)
            }
        }
    }
}
