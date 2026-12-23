import Foundation

/// The slime under a finger, and in the editor.
extension Recipe {
    static let pokes = [
        poke(1, pitch: 520, rise: 0.75, second: (0.052, 760), seconds: 0.19),
        poke(2, pitch: 650, rise: 0.6, second: (0.040, 1020), seconds: 0.17),
        poke(3, pitch: 415, rise: 0.95, second: (0.066, 660), seconds: 0.21),
        poke(4, pitch: 560, rise: 0.4, second: (0.085, 1150), seconds: 0.22),
    ]

    private static func poke(_ number: UInt64, pitch: Double, rise: Double, second: (at: Double, pitch: Double), seconds: Double) -> Recipe {
        Recipe("poke-\(number)", seconds: seconds, level: -21) {
            var chance = Chance(number), track = Track(seconds: seconds)
            // The skin gives, squeaks, and lets go.
            track.add(.squelch(0.07, chance: &chance, resonances: 2, resonance: 7) { pitch * (1.2 + 18 * $0) } level: {
                swell($0, attack: 0.008, decay: 0.022)
            }, gain: 2.4)
            track.add(.bubble(pitch, rise: rise, thickness: 1.1, attack: 0.004), at: 0.005, gain: 0.8)
            track.add(.bubble(second.pitch, rise: rise * 0.7, thickness: 1.2), at: second.at, gain: 0.4)
            track.add(.foam(0.07, count: 9, pitch: (pitch * 1.2)...(pitch * 3.2), chance: &chance), at: 0.006, gain: 0.3)
            return track.withRoom(0.08)
        }
    }

    static let snaps = [
        snap(1, pitch: 330, speed: 19, seconds: 0.36),
        snap(2, pitch: 385, speed: 23, seconds: 0.33),
    ]

    private static func snap(_ number: UInt64, pitch: Double, speed: Double, seconds: Double) -> Recipe {
        Recipe("snap-\(number)", seconds: seconds, level: -17) {
            var chance = Chance(10 + number), track = Track(seconds: seconds)
            let band = Track.tone(seconds) { time in
                pitch * exp2(0.55 * exp(-time / 0.11) * cos(2 * .pi * speed * time))
            } shape: { phase, time in
                let flutter = 1 - 0.45 * exp(-time / 0.2) * (0.5 - 0.5 * cos(2 * .pi * speed * time))
                return tanh(1.6 * (sin(phase) + 0.4 * sin(2 * phase))) * flutter * swell(time, attack: 0.004, decay: 0.085)
            }
            track.add(band.filtered(.low, resonance: 1.4) { 700 + 1500 * exp(-$0 / 0.06) })
            track.add(.squelch(0.08, chance: &chance, resonances: 3) { 1100 - 4000 * $0 } level: {
                swell($0, attack: 0.003, decay: 0.02)
            }, gain: 1.2)
            track.add(.bubble(pitch * 2.1, rise: 0.6), at: 0.03, gain: 0.35)
            track.add(.foam(0.09, count: 10, pitch: 700...1900, chance: &chance), at: 0.004, gain: 0.35)
            return track.withRoom(0.1)
        }
    }

    /// The buttons. Heard all day, so each is one small dry bubble and nothing else to notice.
    static let buttons = [
        button("click-1", pitch: 560, rise: 0.55, seconds: 0.055, level: -25),
        button("click-2", pitch: 610, rise: 0.45, seconds: 0.052, level: -25),
        button("click-3", pitch: 515, rise: 0.65, seconds: 0.058, level: -25),
        button("tick", pitch: 800, rise: 0.35, seconds: 0.04, level: -28),
        button("close", pitch: 520, rise: -0.75, seconds: 0.07, level: -25),
    ]

    private static func button(_ name: String, pitch: Double, rise: Double, seconds: Double, level: Double) -> Recipe {
        Recipe(name, seconds: seconds, level: level) {
            var chance = Chance(UInt64(pitch)), track = Track(seconds: seconds)
            track.add(.bubble(pitch, rise: rise, thickness: 1.7, attack: 0.003))
            // The finger on the skin.
            track.add(.squelch(0.02, chance: &chance, resonances: 2, resonance: 2) { _ in pitch * 1.6 } level: {
                swell($0, attack: 0.003, decay: 0.004)
            }, gain: 0.5)
            return track
        }
    }

    static let editor = [
        Recipe("dress", seconds: 0.13, level: -21) {
            var chance = Chance(30), track = Track(seconds: 0.13)
            track.add(.squelch(0.03, chance: &chance, resonances: 2, resonance: 3) { _ in 700 } level: {
                swell($0, attack: 0.003, decay: 0.006)
            }, gain: 0.6)
            track.add(.bubble(640, rise: 0.5, attack: 0.003), at: 0.003)
            track.add(.foam(0.03, count: 5, pitch: 800...1900, chance: &chance), gain: 0.3)
            return track.withRoom(0.06, seconds: 0.04)
        },
        Recipe("dye", seconds: 0.21, level: -20) {
            var chance = Chance(31), track = Track(seconds: 0.21)
            // Down, then up: swallowed.
            let gulp = Track.tone(0.2) { time in
                330 + 260 * exp(-time / 0.022) + 330 * ramp(time, 0.07...0.17)
            } shape: { phase, time in
                (sin(phase) + 0.25 * sin(2 * phase)) * ramp(time, 0...0.008) * (1 - 0.6 * ramp(time, 0.03...0.07) + 0.5 * ramp(time, 0.07...0.11)) * (1 - ramp(time, 0.11...0.19))
            }
            track.add(gulp)
            track.add(.squelch(0.12, chance: &chance, resonances: 2) { 900 - 4000 * $0 } level: {
                swell($0, attack: 0.01, decay: 0.03)
            }, gain: 2.6)
            track.add(.foam(0.05, count: 6, pitch: 700...1700, chance: &chance), at: 0.1, gain: 0.35)
            track.add(.bubble(900, rise: 0.5), at: 0.13, gain: 0.25)
            return track.withRoom(0.08)
        },
        Recipe("shuffle", seconds: 0.36, level: -20) {
            var chance = Chance(32), track = Track(seconds: 0.36)
            for (start, pitch, gain) in [(0.0, 470.0, 0.85), (0.068, 640, 0.9), (0.128, 560, 0.8), (0.205, 830, 1)] {
                track.add(.bubble(pitch, rise: 0.55, thickness: 1.1, attack: 0.003), at: start, gain: gain)
                track.add(.foam(0.03, count: 4, pitch: (pitch * 1.3)...(pitch * 2.6), chance: &chance), at: start, gain: gain * 0.3)
            }
            return track.withRoom(0.09)
        },
    ]
}
