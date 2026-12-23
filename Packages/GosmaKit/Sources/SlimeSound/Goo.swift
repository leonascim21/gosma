import Foundation

/// What wet, rubbery things sound like.
extension Track {
    /// An oscillator whose pitch moves. The shape gets the phase in radians and the time.
    static func tone(_ seconds: Double, pitch: (Double) -> Double, shape: (_ phase: Double, _ time: Double) -> Double) -> Track {
        var phase = 0.0
        return Track(seconds: seconds) { time in
            phase += 2 * .pi * pitch(time) / rate
            return shape(phase, time)
        }
    }

    /// An air bubble closing in liquid. It rings at the pitch its size gives it (Minnaert), smaller bubbles
    /// die sooner, and the pitch climbs as it closes.
    /// - rise: how many octaves it climbs while it rings.
    /// - thickness: goo damps a bubble more than water, which is 1.
    static func bubble(_ pitch: Double, rise: Double = 0.5, thickness: Double = 1, attack: Double = 0.002) -> Track {
        let radius = 3 / pitch
        let damping = (0.13 / radius + 0.0072 * pow(radius, -1.5)) * thickness
        return tone(attack + 7 / damping) { time in
            pitch * exp2(rise * min(time * damping / 3, 1.5))
        } shape: { phase, time in
            (sin(phase) + 0.12 * sin(2 * phase)) * swell(time, attack: attack, decay: 1 / damping)
        }
    }

    /// A crowd of small bubbles, dense at first. A single bubble is a blip; the crowd is what sounds wet.
    static func foam(_ seconds: Double, count: Int, pitch: ClosedRange<Double>, chance: inout Chance) -> Track {
        var result = Track(seconds: seconds + 0.06)
        for _ in 0..<count {
            let start = seconds * pow(chance.pick(0...1), 1.6), own = chance.pitch(pitch)
            let gain = chance.pick(0.4...1) * pow(pitch.lowerBound / own, 0.4) * exp(-start / seconds)
            result.add(bubble(own, rise: chance.pick(0.2...0.9)), at: start, gain: gain)
        }
        return result
    }

    /// The weight behind a blow: a falling tone with soft overtones, so a small speaker still carries it.
    static func body(from high: Double, to low: Double, fall: Double, decay: Double, drive: Double = 2) -> Track {
        tone(decay * 7) { low + (high - low) * exp(-$0 / fall) } shape: { phase, time in
            // The offset adds even overtones; saturation alone gives the hollow, odd ones.
            tanh(drive * swell(time, attack: 0.003, decay: decay) * (sin(phase) + 0.35 * sin(2 * phase + 0.6)))
        }
    }

    /// Goo squeezed, torn or sucked: noise through a few narrow resonances that wander quickly.
    static func squelch(
        _ seconds: Double, chance: inout Chance, resonances: Int = 4, resonance: Double = 5,
        center: (Double) -> Double, level: (Double) -> Double
    ) -> Track {
        var result = Track(seconds: seconds)
        for index in 0..<resonances {
            // Spread over two octaves around the center, each on its own path.
            let spread = Double(index) / Double(resonances - 1) * 2 - 1
            let speed = chance.pick(9...23), phase = chance.pick(0...(2 * .pi)), reach = chance.pick(0.15...0.35)
            var filter = Filter(mode: .band, resonance: resonance)
            // Goo tears in lumps: without this the noise hisses.
            var lumps = Filter(mode: .low, resonance: 0.7)
            let band = Track(seconds: seconds) { time in
                let lump = max(0, 0.5 + 5 * lumps.process(chance.pick(-1...1), frequency: 45))
                let path = center(time) * exp2(spread + reach * sin(2 * .pi * speed * time + phase))
                let sound = filter.process(chance.pick(-1...1) * lump, frequency: path) * level(time)
                return sound * (1 - ramp(time, (seconds * 0.7)...seconds))
            }
            result.add(band, gain: exp2(-max(0, spread)))
        }
        return result
    }

    /// One note of the voice all motifs share: a soft mallet on goo. It scoops up into the pitch and wobbles there.
    /// - bend: further pitch movement over time, in semitones.
    static func note(_ pitch: Double, decay: Double = 0.16, wobble: Double = 0.5, bend: (Double) -> Double = { _ in 0 }) -> Track {
        let seconds = 0.012 + decay * 7
        let voice = tone(seconds) { time in
            let scoop = -3.5 * exp(-time / 0.016)
            let sway = wobble * exp(-time / 0.25) * sin(2 * .pi * 7 * time)
            return pitch * exp2((scoop + sway + bend(time)) / 12)
        } shape: { phase, time in
            let overtones = 0.32 * sin(2 * phase) * exp(-time / 0.09) + 0.16 * sin(3 * phase) * exp(-time / 0.05)
                + 0.08 * sin(4 * phase) * exp(-time / 0.03)
            return (sin(phase) + overtones) * swell(time, attack: 0.006, decay: decay)
        }
        // A mouth that opens and closes again.
        var result = voice.filtered(.low, resonance: 1.6) { pitch * (1.1 + 2.4 * sin(.pi * min($0 / 0.16, 1))) }
        var chance = Chance(UInt64(pitch))
        result.add(bubble(pitch * 1.5, rise: 0.4, thickness: 1.4), gain: 0.22)
        result.add(foam(0.05, count: 4, pitch: (pitch * 1.4)...(pitch * 3), chance: &chance), gain: 0.24)
        return result
    }

    /// A very short, diffuse tail that glues the parts together, as if they were in the same small place.
    func withRoom(_ amount: Double, seconds: Double = 0.06) -> Track {
        var chance = Chance(77), result = self
        let dull = filtered(.low, 2200)
        for tap in 0..<36 {
            let delay = 0.004 + seconds * (Double(tap) + chance.pick(0...1)) / 36
            let sign: Double = Bool.random(using: &chance) ? 1 : -1
            result.add(dull, at: delay, gain: sign * amount * exp(-4 * delay / seconds))
        }
        return result
    }
}

/// Rises smoothly, then dies away.
func swell(_ time: Double, attack: Double, decay: Double) -> Double {
    time < attack ? 0.5 - 0.5 * cos(.pi * time / attack) : exp(-(time - attack) / decay)
}

/// 0 before the range, 1 after it, smooth in between.
func ramp(_ time: Double, _ range: ClosedRange<Double>) -> Double {
    let x = min(max((time - range.lowerBound) / (range.upperBound - range.lowerBound), 0), 1)
    return x * x * (3 - 2 * x)
}
