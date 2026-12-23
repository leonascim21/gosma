import Foundation

/// A stretch of mono audio being put together.
struct Track: Sendable {
    static let rate = 44_100.0

    var samples: [Double]

    init(seconds: Double) {
        samples = Array(repeating: 0, count: Int(seconds * Self.rate))
    }

    /// Samples a signal, given the time in seconds.
    init(seconds: Double, _ signal: (Double) -> Double) {
        samples = (0..<Int(seconds * Self.rate)).map { signal(Double($0) / Self.rate) }
    }

    /// Lays another track over this one; whatever runs past the end is dropped.
    mutating func add(_ other: Track, at start: Double = 0, gain: Double = 1) {
        let offset = Int(start * Self.rate)
        for index in 0..<min(other.samples.count, max(0, samples.count - offset)) {
            samples[index + offset] += other.samples[index] * gain
        }
    }

    func map(_ transform: (_ sample: Double, _ time: Double) -> Double) -> Track {
        var result = self
        for index in samples.indices {
            result.samples[index] = transform(samples[index], Double(index) / Self.rate)
        }
        return result
    }

    func filtered(_ mode: Filter.Mode, _ frequency: Double, resonance: Double = 0.7) -> Track {
        filtered(mode, resonance: resonance) { _ in frequency }
    }

    /// Filters with a cutoff that may move over time.
    func filtered(_ mode: Filter.Mode, resonance: Double = 0.7, frequency: (Double) -> Double) -> Track {
        var filter = Filter(mode: mode, resonance: resonance)
        return map { filter.process($0, frequency: frequency($1)) }
    }

    /// The loudest 50 ms, as a root mean square.
    var loudness: Double {
        let window = Int(0.05 * Self.rate)
        var sum = 0.0, loudest = 0.0
        for index in samples.indices {
            sum += samples[index] * samples[index]
            if index >= window { sum -= samples[index - window] * samples[index - window] }
            loudest = max(loudest, sum)
        }
        return (loudest / Double(window)).squareRoot()
    }
}

/// A state variable filter: stable while its cutoff sweeps fast, which is what makes noise sound wet.
struct Filter {
    enum Mode { case low, band, high }

    let mode: Mode
    let resonance: Double
    private var band = 0.0, low = 0.0

    init(mode: Mode, resonance: Double) {
        self.mode = mode
        self.resonance = resonance
    }

    mutating func process(_ input: Double, frequency: Double) -> Double {
        let g = tan(.pi * min(max(frequency, 20), 18_000) / Track.rate), k = 1 / resonance
        let high = (input - (g + k) * band - low) / (1 + g * (g + k))
        let newBand = band + g * high
        let newLow = low + g * newBand
        band = newBand + g * high
        low = newLow + g * newBand
        return switch mode {
        case .low: newLow
        // Unity gain at the center, whatever the resonance.
        case .band: newBand * k
        case .high: high
        }
    }
}

/// Repeatable chance (SplitMix64): a sound must render the same every time.
struct Chance: RandomNumberGenerator {
    private var state: UInt64

    init(_ seed: UInt64) { state = seed &* 0x9E37_79B9_7F4A_7C15 }

    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }

    mutating func pick(_ range: ClosedRange<Double>) -> Double { .random(in: range, using: &self) }

    /// Even in pitch rather than in hertz.
    mutating func pitch(_ range: ClosedRange<Double>) -> Double {
        exp(pick(log(range.lowerBound)...log(range.upperBound)))
    }
}
