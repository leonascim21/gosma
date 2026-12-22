import DuelCore
import SwiftUI

/// Keeps one slime alive between frames. Deliberately not observable: the timeline asks for each
/// frame, so nothing here should invalidate a view.
final class SlimeSimulation {
    var size = CGSize.zero
    private var slime: SlimeCharacter?
    private var clock = FrameClock()
    private var touchStart: Date?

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

    func drag(from start: CGPoint, by translation: CGSize, at date: Date) {
        let scale = SlimeStage.scale(in: size)
        guard scale > 0 else { return }
        if touchStart == nil {
            touchStart = date
            let floor = SlimeStage.floor(in: size)
            slime?.grab(at: Vec(start.x - floor.x, start.y - floor.y) / scale)
        }
        slime?.pull(by: Vec(translation.width, translation.height) / scale)
    }

    func finishTouch(translation: CGSize, at date: Date) {
        if let touchStart, date.timeIntervalSince(touchStart) < 0.35, Vec(translation.width, translation.height).length < 10 {
            slime?.tickle()
        }
        endTouch()
    }

    func endTouch() {
        touchStart = nil
        slime?.release()
    }
}

/// Turns timeline dates into steps, swallowing pauses.
struct FrameClock {
    private var last: Date?

    mutating func elapsed(until date: Date) -> Double {
        defer { last = date }
        guard let last else { return 0 }
        let elapsed = date.timeIntervalSince(last)
        // A long gap means we were paused: carry on from where we stopped.
        return elapsed > 0.25 ? 1.0 / 60 : max(elapsed, 0)
    }
}
