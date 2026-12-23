import DuelCore
import Foundation
import Testing
@testable import SlimeKit

struct FrameClockTests {
    /// Late enough for dates to be as coarse as they are on a real phone.
    private let start = Date(timeIntervalSinceReferenceDate: 820_000_000)

    @Test(arguments: [30.0, 60.0]) func `every frame of a steady display moves the arena equally far`(rate: Double) {
        let simulation = ArenaSimulation(), fighter = ArenaFighter(look: SlimeLook())
        func tick(_ frame: Int) -> Double {
            simulation.tick(to: start + Double(frame) / rate, left: fighter, right: fighter, attack: nil, isCalm: false).scene.left.time
        }
        var last = tick(0)
        for frame in 1...300 {
            let time = tick(frame)
            #expect(abs(time - last - 1 / rate) < 1e-9)
            last = time
        }
    }

    @Test(arguments: [30.0, 60.0]) func `every frame of a steady display moves a slime equally far`(rate: Double) {
        let simulation = SlimeSimulation()
        func tick(_ frame: Int) -> Double {
            simulation.tick(to: start + Double(frame) / rate, look: SlimeLook(), mood: .idle, vitality: 1, isCalm: false).time
        }
        var last = tick(0)
        for frame in 1...300 {
            let time = tick(frame)
            #expect(abs(time - last - 1 / rate) < 1e-9)
            last = time
        }
    }

    @Test func `a pause is swallowed, and time never runs backward`() {
        var clock = FrameClock()
        #expect(clock.elapsed(until: start) == 0)
        #expect(clock.elapsed(until: start + 3600) == 1.0 / 60)
        #expect(clock.elapsed(until: start) == 0)
        #expect(abs(clock.elapsed(until: start + 0.0125) - 0.0125) < 1e-6)
    }
}
