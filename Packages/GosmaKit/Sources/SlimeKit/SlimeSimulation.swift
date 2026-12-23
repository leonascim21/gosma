import DuelCore
import SwiftUI

/// Keeps one slime alive between frames. Deliberately not observable: the timeline asks for each
/// frame, so nothing here should invalidate a view.
final class SlimeSimulation: TouchableSlimes {
    var size = CGSize.zero
    var touchStart: Date?
    private var slime: SlimeCharacter?
    private var clock = FrameClock()

    func tick(to date: Date, look: SlimeLook, mood: SlimeMood, vitality: Double, isCalm: Bool) -> SlimeCharacter {
        var current = slime.take()
            ?? SlimeCharacter(look: look, mood: mood, vitality: vitality, seed: .random(in: 0..<40))
        current.look = look
        current.mood = mood
        current.vitality = vitality
        current.isCalm = isCalm
        current.advance(by: clock.elapsed(until: date))
        slime = current
        return current
    }

    // MARK: Touch

    func grab(at point: CGPoint) {
        let scale = SlimeStage.scale(in: size), floor = SlimeStage.floor(in: size)
        guard scale > 0 else { return }
        slime?.grab(at: Vec(point.x - floor.x, point.y - floor.y) / scale)
    }

    func pull(by translation: CGSize) {
        let scale = SlimeStage.scale(in: size)
        guard scale > 0 else { return }
        slime?.pull(by: Vec(translation.width, translation.height) / scale)
    }

    func poke() -> Bool {
        slime?.tickle()
        return slime != nil
    }

    func release() { slime?.release() }
}

/// Turns timeline dates into steps, swallowing pauses.
struct FrameClock {
    private var last: Date?

    mutating func elapsed(until date: Date) -> Double {
        defer { last = date }
        guard let last else { return 0 }
        let elapsed = date.timeIntervalSince(last)
        // A long gap means we were paused: carry on from where we stopped.
        guard elapsed <= 0.25 else { return 1.0 / 60 }
        // Frame dates are a hair off the display's rhythm. Taken literally, that hair costs one frame a
        // step and gives it to the next, which shows as judder.
        let whole = (elapsed / SoftBody.timeStep).rounded() * SoftBody.timeStep
        return max(abs(elapsed - whole) < 0.001 ? whole : elapsed, 0)
    }
}
