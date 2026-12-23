import Foundation

/// How to make one of the app's sounds.
public struct Recipe: Sendable {
    /// Peaks stay under this: -1.4 dBFS.
    static let ceiling = 0.85

    /// The name of the file, without its extension.
    public let name: String
    public let seconds: Double
    /// How loud its loudest moment is on a phone speaker, in dB, so the sounds sit well together.
    let level: Double
    let mix: @Sendable () -> Track

    init(_ name: String, seconds: Double, level: Double, mix: @escaping @Sendable () -> Track) {
        self.name = name
        self.seconds = seconds
        self.level = level
        self.mix = mix
    }

    public static let all = pokes + snaps + attack + splats + motifs + editor + buttons

    /// The finished sound, between -1 and 1 at 44.1 kHz.
    public func render() -> [Double] {
        var track = Track(seconds: seconds)
        // The deepest part is lost on a phone and only eats headroom.
        track.add(mix().filtered(.high, 110))
        // A phone speaker plays almost nothing below 250 Hz, so that part doesn't count.
        let gain = pow(10, level / 20) / track.filtered(.high, 250).loudness
        return track.map { sample, time in
            let edges = ramp(time, 0...0.003) * (1 - ramp(time, (seconds - 0.02)...(seconds - 0.0005)))
            return Self.limit(sample * gain) * edges
        }.samples
    }

    /// Leaves quiet samples alone and rounds the peaks off towards the ceiling.
    private static func limit(_ sample: Double) -> Double {
        let knee = 0.5, room = ceiling - knee
        guard abs(sample) > knee else { return sample }
        return (knee + room * tanh((abs(sample) - knee) / room)) * (sample < 0 ? -1 : 1)
    }
}
