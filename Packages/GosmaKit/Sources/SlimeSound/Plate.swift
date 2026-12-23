import Foundation

/// A small, dull plate: eight echoes that keep feeding each other. The bass stays out of it.
private struct Plate {
    private var lines = [1433, 1601, 1867, 2053, 2251, 2399, 2617, 2797].map { Delay(frames: $0) }
    private var smears = [[142, 379, 107, 277], [151, 359, 113, 263]].map { $0.map { Delay(frames: $0) } }
    private var dull = Array(repeating: 0.0, count: 8)
    private var rumble = [Filter(mode: .high, resonance: 0.7), Filter(mode: .high, resonance: 0.7)]

    /// Seconds until the echoes are 60 dB down.
    static let tail = 0.9

    mutating func process(_ left: Double, _ right: Double) -> (left: Double, right: Double) {
        var input = [rumble[0].process(left, frequency: 260), rumble[1].process(right, frequency: 260)]
        for side in 0..<2 {
            // Smears each onset, so that no single echo can be told apart.
            for index in smears[side].indices {
                let late = smears[side][index].out, now = input[side] + 0.6 * late
                smears[side][index].push(now)
                input[side] = late - 0.6 * now
            }
        }
        var sum = 0.0
        for index in lines.indices {
            dull[index] += 0.42 * (lines[index].out - dull[index])
            sum += dull[index]
        }
        var output = [0.0, 0.0]
        for index in lines.indices {
            let echo = dull[index], side = index % 2
            output[side] += index % 4 < 2 ? echo : -echo
            let gain = pow(10, -3 * Double(lines[index].frames) / Track.rate / Self.tail)
            lines[index].push(input[side] + gain * (echo - sum / 4))
        }
        return (output[0] * 0.35, output[1] * 0.35)
    }
}

private struct Delay {
    private var samples: [Double]
    private var place = 0

    init(frames: Int) { samples = Array(repeating: 0, count: frames) }

    var frames: Int { samples.count }
    var out: Double { samples[place] }

    mutating func push(_ sample: Double) {
        samples[place] = sample
        place = place + 1 == samples.count ? 0 : place + 1
    }
}

extension Stereo {
    /// Only the reverberation of this loop, already ringing when the loop begins.
    func throughPlate() -> Stereo {
        var plate = Plate(), result = Stereo(frames: left.count)
        for frame in left.indices.suffix(Int(2 * Plate.tail * Track.rate)) { _ = plate.process(left[frame], right[frame]) }
        for frame in left.indices { (result.left[frame], result.right[frame]) = plate.process(left[frame], right[frame]) }
        return result
    }
}
