import Foundation

/// The attack, in the order it is heard: leap, thump, splat, plop.
extension Recipe {
    static let attack = [
        Recipe("leap", seconds: 0.39, level: -17) {
            var chance = Chance(40), track = Track(seconds: 0.39)
            // Without the wobble it would be a slide whistle.
            let wobble = { (time: Double) in ramp(time, 0...0.06) * sin(2 * .pi * 12 * time) }
            let pitch = { (time: Double) in 250 * exp2(1.75 * pow(ramp(time, -0.05...0.37), 1.2) + 0.1 * wobble(time)) }
            let level = { (time: Double) in ramp(time, 0...0.05) * (1 - ramp(time, 0.17...0.36)) * (1 - 0.25 * wobble(time)) }
            let stretch = Track.tone(0.38, pitch: pitch) { phase, time in
                tanh(1.3 * (sin(phase) + 0.35 * sin(2 * phase) + 0.12 * sin(3 * phase))) * level(time)
            }
            track.add(stretch.filtered(.low, resonance: 1.3) { pitch($0) * 2.2 }, gain: 0.8)
            track.add(.squelch(0.38, chance: &chance, resonances: 2, resonance: 4) { pitch($0) * 1.8 } level: { level($0) }, gain: 6.5)
            // The feet come unstuck.
            track.add(.bubble(420, rise: 0.8), gain: 0.5)
            track.add(.foam(0.1, count: 8, pitch: 600...1600, chance: &chance), gain: 0.3)
            return track.withRoom(0.08)
        },
        Recipe("thump", seconds: 0.17, level: -10) {
            var chance = Chance(41), track = Track(seconds: 0.17)
            track.add(.body(from: 240, to: 100, fall: 0.03, decay: 0.028), gain: 0.55)
            // The same blow higher up, for speakers without bass.
            track.add(.body(from: 680, to: 240, fall: 0.034, decay: 0.022, drive: 2.4))
            track.add(.squelch(0.04, chance: &chance, resonances: 2, resonance: 1.5) { _ in 800 } level: {
                swell($0, attack: 0.002, decay: 0.012)
            }, gain: 3)
            return track.withRoom(0.06, seconds: 0.04)
        },
        Recipe("plop", seconds: 0.22, level: -16) {
            var chance = Chance(42), track = Track(seconds: 0.22)
            track.add(.body(from: 330, to: 170, fall: 0.025, decay: 0.03, drive: 1.4), gain: 0.7)
            track.add(.bubble(400, rise: 0.7, attack: 0.005), at: 0.018, gain: 0.9)
            // It bounces once.
            track.add(.body(from: 360, to: 230, fall: 0.02, decay: 0.018, drive: 1), at: 0.105, gain: 0.3)
            track.add(.bubble(560, rise: 0.5), at: 0.115, gain: 0.3)
            track.add(.foam(0.06, count: 8, pitch: 600...1500, chance: &chance), at: 0.01, gain: 0.3)
            return track.withRoom(0.08)
        },
    ]

    static let splats = [
        splat(1, center: 900, droplets: 13, seconds: 0.72),
        splat(2, center: 760, droplets: 11, seconds: 0.78),
        splat(3, center: 1050, droplets: 15, seconds: 0.66),
        Recipe("splat-big", seconds: 1.45, level: -9.5) {
            var chance = Chance(54), track = splash(&chance, center: 720, size: 1.5, droplets: 22, until: 0.95, seconds: 1.45)
            // What is left settles into a puddle, with a few last bubbles.
            track.add(.squelch(0.7, chance: &chance, resonances: 3) { 620 - 350 * $0 } level: {
                ramp($0, 0...0.1) * exp(-$0 / 0.22)
            }, at: 0.12, gain: 2.2)
            for (start, pitch, gain) in [(0.72, 360.0, 0.2), (0.93, 440, 0.16), (1.06, 320, 0.15), (1.25, 500, 0.09)] {
                track.add(.bubble(pitch, rise: 0.8, attack: 0.012), at: start, gain: gain)
            }
            return track.withRoom(0.09)
        },
    ]

    private static func splat(_ number: UInt64, center: Double, droplets: Int, seconds: Double) -> Recipe {
        Recipe("splat-\(number)", seconds: seconds, level: -11) {
            var chance = Chance(50 + number)
            return splash(&chance, center: center, size: 1, droplets: droplets, until: seconds - 0.1, seconds: seconds).withRoom(0.09)
        }
    }

    /// A slime bursts: a slap, goo tearing, a cloud of bubbles, then droplets pattering down.
    private static func splash(
        _ chance: inout Chance, center: Double, size: Double, droplets: Int, until end: Double, seconds: Double
    ) -> Track {
        var track = Track(seconds: seconds)
        track.add(.body(from: center * 0.5, to: center * 0.2, fall: 0.03 * size, decay: 0.032 * size, drive: 1.5), gain: 0.45)
        track.add(.squelch(0.4 * size, chance: &chance) { center * (0.75 + 0.9 * exp(-$0 / (0.05 * size))) } level: {
            swell($0, attack: 0.007, decay: 0.045 * size) + 0.25 * swell($0, attack: 0.03, decay: 0.09 * size)
        }, gain: 1.6)
        let sizes = (center * 0.4 / size)...(center * 1.7)
        track.add(.foam(0.11 * size, count: Int(20 * size), pitch: sizes, chance: &chance), at: 0.004, gain: 0.35)
        for index in 0..<droplets {
            // Dense at first, then fewer and smaller.
            let place = (Double(index) + chance.pick(0...1)) / Double(droplets)
            let start = 0.14 + (end - 0.14) * pow(place, 1.35), pitch = chance.pitch(560...1700) * (1 + 0.2 * place)
            let gain = chance.pick(0.12...0.3) * (1 - 0.75 * place)
            track.add(.bubble(pitch, rise: chance.pick(0.3...1), thickness: 0.9, attack: 0.0015), at: start, gain: gain)
        }
        return track
    }
}
