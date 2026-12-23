import Foundation

/// One note as an instrument gets to play it.
struct Strike {
    /// In hertz. Percussion ignores it.
    let pitch: Double
    /// When it starts and how long it is held, in seconds.
    let start: Double
    let length: Double
    let velocity: Double

    /// 1 while the note is held, then down to 0 as it is let go.
    func hold(_ time: Double, release: Double) -> Double { 1 - ramp(time, length...(length + release)) }
}

/// The band. Everything is played softly: the harder a note is struck, the brighter it gets, not just louder.
extension Track {
    /// The app's mallet on goo, calmed down enough to listen to for a minute.
    static func mallet(_ strike: Strike) -> Track {
        let pitch = strike.pitch, velocity = strike.velocity, decay = 0.42 * pow(523 / pitch, 0.6), release = 0.3
        var result = tone(min(strike.length + release, decay * 6)) { time in
            let scoop = -0.7 * exp(-time / 0.014), sway = 0.07 * ramp(time, 0.05...0.3) * sin(2 * .pi * 5.3 * time)
            return pitch * exp2((scoop + sway) / 12)
        } shape: { phase, time in
            // The twin, a hair out of tune, keeps a long note alive.
            let ring = 0.75 * sin(phase) + 0.25 * sin(phase * 1.0021)
            let bloom = 0.4 * velocity * sin(2 * phase) * exp(-time / 0.16)
            let wood = 0.24 * velocity * velocity * sin(3.93 * phase) * exp(-time / 0.022)
            return (ring + bloom + wood) * swell(time, attack: 0.007, decay: decay) * strike.hold(time, release: release)
        }
        result.add(.bubble(pitch * 1.5, rise: 0.3, thickness: 1.6, attack: 0.004), gain: 0.1 * velocity)
        return result.scaled(velocity)
    }

    /// A drowsy electric piano: a sine bent by another, which straightens as the note fades.
    static func keys(_ strike: Strike) -> Track {
        let pitch = strike.pitch, velocity = strike.velocity, release = 0.35
        return tone(strike.length + release) { _ in pitch } shape: { phase, time in
            let bend = 1.5 * velocity * exp(-time / 0.35) + 0.12
            let voices = sin(phase + bend * sin(phase)) + 0.45 * sin(1.0017 * phase + 0.8 * bend * sin(1.0017 * phase))
            return voices * swell(time, attack: 0.014, decay: 1.3) * strike.hold(time, release: release)
        }.scaled(0.7 * velocity)
    }

    /// The bed under the chords. Its phase follows the clock of the piece, so a note held from one chord to
    /// the next fades into itself, even across the end of the loop.
    static func pad(_ strike: Strike) -> Track {
        let fade = 0.32, loop = Soundtrack.seconds
        func locked(_ frequency: Double) -> Double { 2 * .pi * (frequency * loop).rounded() / loop }
        let first = locked(strike.pitch * 0.9995), second = locked(strike.pitch * 1.0015), breath = locked(0.21)
        return Track(seconds: strike.length + fade) { time in
            let clock = strike.start + time
            func voice(_ phase: Double) -> Double { sin(phase) + 0.34 * sin(2 * phase) + 0.13 * sin(3 * phase) + 0.05 * sin(4 * phase) }
            let level = ramp(time, 0...fade) * strike.hold(time, release: fade)
            return (voice(first * clock) + 0.35 * voice(second * clock)) * level * (1 + 0.12 * sin(breath * clock + strike.pitch))
        }.scaled(0.5 * strike.velocity)
    }

    /// Round and short of breath. The saturation puts its tune in the overtones, where a phone can play it.
    static func bass(_ strike: Strike) -> Track {
        let pitch = strike.pitch, velocity = strike.velocity, release = 0.09
        return tone(strike.length + release) { pitch * exp2(-1.2 * exp(-$0 / 0.018) / 12) } shape: { phase, time in
            let level = swell(time, attack: 0.009, decay: 0.75) * strike.hold(time, release: release)
            let drive = (0.6 + 1.4 * velocity) * (0.5 + 0.5 * exp(-time / 0.25))
            return level * (tanh(drive * (sin(phase) + 0.6 * sin(2 * phase + 0.5) + 0.5 * sin(3 * phase))) + 0.3 * sin(2 * phase))
        }.filtered(.low, 900).scaled(velocity)
    }

    /// A bubble that happens to be in tune.
    static func drop(_ strike: Strike) -> Track {
        bubble(strike.pitch, rise: 0.35, thickness: 0.8, attack: 0.005).scaled(strike.velocity)
    }

    /// The voice of the little tunes, kept short: it chuckles.
    static func chuckle(_ strike: Strike) -> Track {
        note(strike.pitch, decay: 0.045 + 0.03 * strike.velocity, wobble: 0.3).scaled(strike.velocity)
    }

    /// A foot in goo.
    static func kick(_ strike: Strike) -> Track {
        var result = body(from: 150, to: 62, fall: 0.03, decay: 0.05, drive: 1.2)
        result.add(body(from: 460, to: 210, fall: 0.022, decay: 0.026, drive: 1), gain: 1)
        return result.scaled(strike.velocity)
    }

    /// Where a snare would be: a handful of goo, squeezed.
    static func squish(_ strike: Strike) -> Track {
        var chance = Chance(UInt64(strike.start * 1000) + 5)
        var result = squelch(0.12, chance: &chance, resonances: 3, resonance: 2.5) { 1250 - 3200 * $0 } level: {
            swell($0, attack: 0.007, decay: 0.03)
        }
        result.add(bubble(610, rise: 0.5, thickness: 1.3, attack: 0.004), gain: 0.1)
        return result.scaled(strike.velocity)
    }

    /// Where a shaker would be: a few tiny bubbles.
    static func patter(_ strike: Strike) -> Track {
        var chance = Chance(UInt64(strike.start * 1000) + 9)
        return foam(0.035, count: 6, pitch: 1300...3000, chance: &chance).filtered(.low, 2600).scaled(strike.velocity)
    }

    func scaled(_ gain: Double) -> Track { map { sample, _ in sample * gain } }
}
