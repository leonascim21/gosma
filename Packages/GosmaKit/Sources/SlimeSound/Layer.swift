import Foundation

/// One instrument with its line and its place in the room.
struct Part: Sendable {
    let line: Line
    let gain: Double
    /// From -1, left, to 1, right.
    var pan = 0.0
    /// How far the notes spread around that place, the high ones to the right.
    var spread = 0.0
    /// How much of it reaches the plate.
    var room = 0.0
    /// Seconds behind the beat.
    var lag = 0.0
    /// How many seconds early or late a note can be: nobody plays exactly on the grid.
    var looseness = 0.004
    let instrument: @Sendable (Strike) -> Track

    init(
        _ line: Line, gain: Double, pan: Double = 0, spread: Double = 0, room: Double = 0, lag: Double = 0,
        looseness: Double = 0.004, instrument: @escaping @Sendable (Strike) -> Track
    ) {
        self.line = line
        self.gain = gain
        self.pan = pan
        self.spread = spread
        self.room = room
        self.lag = lag
        self.looseness = looseness
        self.instrument = instrument
    }
}

/// One of the soundtrack's files. All layers last equally long, so they can play in sync.
public struct Layer: Sendable {
    public let name: String
    let parts: [Part]

    public static let all = [calm, duel]

    /// The finished music between -1 and 1. Whatever rings past the end is already in the beginning.
    public func render() -> Stereo {
        var mix = Stereo(frames: Soundtrack.frames), send = mix
        for (index, part) in parts.enumerated() {
            var chance = Chance(UInt64(100 + index))
            for note in part.line.notes {
                let start = Soundtrack.time(note.step), pitch = note.pitch ?? 0
                let strike = Strike(
                    pitch: pitch, start: start, length: Soundtrack.time(note.step + note.steps) - start,
                    velocity: note.velocity * chance.pick(0.93...1.07)
                )
                let sound = part.instrument(strike), late = part.lag + part.looseness * chance.pick(-1...1)
                let pan = part.pan + part.spread * Double((note.key ?? 67) - 67) / 12
                mix.add(sound, at: start + late, gain: part.gain, pan: pan)
                if part.room > 0 { send.add(sound, at: start + late, gain: part.gain * part.room, pan: pan) }
            }
        }
        mix.add(send.throughPlate())
        return mix
    }
}

extension Soundtrack {
    static let seconds = Double(bars * 4) * 60 / tempo
    static let frames = Int((seconds * Track.rate).rounded())

    /// When a step sounds. The second eighth of each beat comes a little late: that is the swing.
    static func time(_ step: Int) -> Double {
        (Double(step / 2) + (step.isMultiple(of: 2) ? 0 : 0.58)) * 60 / tempo
    }
}

/// Stereo audio that loops.
public struct Stereo: Equatable, Sendable {
    public internal(set) var left: [Double]
    public internal(set) var right: [Double]

    init(frames: Int) {
        left = Array(repeating: 0, count: frames)
        right = left
    }

    /// 16-bit samples, left and right in turn.
    public var pcm: [Int16] {
        zip(left, right).flatMap { [Int16(($0 * 32_767).rounded()), Int16(($1 * 32_767).rounded())] }
    }

    /// Adds a track around the loop, equally loud wherever it is placed.
    mutating func add(_ track: Track, at start: Double, gain: Double, pan: Double) {
        let angle = (min(max(pan, -1), 1) + 1) * .pi / 4, toLeft = gain * cos(angle), toRight = gain * sin(angle)
        var frame = Int((start * Track.rate).rounded())
        if frame < 0 { frame += left.count }
        for sample in track.samples {
            if frame >= left.count { frame -= left.count }
            left[frame] += sample * toLeft
            right[frame] += sample * toRight
            frame += 1
        }
    }

    mutating func add(_ other: Stereo) {
        for frame in left.indices {
            left[frame] += other.left[frame]
            right[frame] += other.right[frame]
        }
    }
}
