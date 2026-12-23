import AVFAudio
import Foundation
import Testing
@testable import SlimeSound

struct SoundtrackTests {
    private static let rendered = Dictionary(uniqueKeysWithValues: Layer.all.map { ($0.name, $0.render()) })
    private static let barFrames = Soundtrack.frames / Soundtrack.bars

    private func layer(_ name: String) throws -> Stereo { try #require(Self.rendered[name]) }

    private func together() throws -> Stereo {
        var sum = try layer("music-calm")
        sum.add(try layer("music-duel"))
        return sum
    }

    @Test func `a line reads as it is written`() {
        let notes = Line(velocity: 9, ["C5 - . Bb4+D5:3 - - . F2", "- . 6 . . . . ."]).notes
        #expect(notes.map(\.name) == ["C5", "Bb4", "D5", "F2", nil])
        #expect(notes.map(\.step) == [0, 3, 3, 7, 10])
        #expect(notes.map(\.steps) == [2, 3, 3, 2, 1])
        #expect(notes.map { Int($0.velocity * 9) } == [9, 3, 3, 9, 6])
        #expect(Line.Note.key("Bb4") == 70)
    }

    @Test func `both layers last the same whole number of bars`() throws {
        #expect(Layer.all.map(\.name) == ["music-calm", "music-duel"])
        #expect(Double(Self.barFrames) == 4 * 60 / Soundtrack.tempo * Track.rate)
        for layer in Layer.all {
            #expect(try self.layer(layer.name).left.count == Self.barFrames * Soundtrack.bars)
            #expect(layer.parts.allSatisfy { $0.line.bars == Soundtrack.bars })
        }
    }

    @Test func `every note belongs to F major or to the chord of its bar`() throws {
        let scale = Set(["F", "G", "A", "Bb", "C", "D", "E"].map { Line.Note.key($0 + "4") % 12 })
        for layer in Layer.all {
            for note in layer.parts.flatMap(\.line.notes) {
                guard let key = note.key else { continue }
                let bar = note.step / Line.stepsInBar
                let chord = Line(velocity: 5, [Soundtrack.harmony[bar].chord]).notes.compactMap(\.key).map { $0 % 12 }
                #expect(scale.union(chord).contains(key % 12), "\(note.name ?? "") in bar \(bar + 1) of \(layer.name)")
            }
        }
    }

    /// The pad's notes overlap, so they must meet in phase, or a chord would lose a voice for a moment.
    @Test func `a note held from one chord to the next doesn't drop out`() throws {
        let pad = try #require(Layer.calm.parts.first), music = Layer(name: "pad", parts: [pad]).render()
        let samples = zip(music.left, music.right).map(+), window = 8820
        func level(of pitch: Double, around frame: Int) -> Double {
            var x = 0.0, y = 0.0
            for index in 0..<window {
                let phase = 2 * .pi * Double(index) / Double(window)
                let sample = samples[(frame - window / 2 + index + samples.count) % samples.count] * (1 - cos(phase))
                x += sample * cos(phase * pitch * Double(window) / Track.rate)
                y += sample * sin(phase * pitch * Double(window) / Track.rate)
            }
            return hypot(x, y)
        }
        for note in pad.line.notes {
            let end = note.step + note.steps
            guard let pitch = note.pitch,
                  pad.line.notes.contains(where: { $0.step == end % (Soundtrack.bars * Line.stepsInBar) && $0.name == note.name })
            else { continue }
            let change = Int(Soundtrack.time(end) * Track.rate)
            // They cross in the first third of a second.
            let lowest = stride(from: 0, through: 14_000, by: 2000).map { level(of: pitch, around: change + $0) }.min() ?? 0
            let usual = max(level(of: pitch, around: change - 20_000), level(of: pitch, around: change + 30_000))
            #expect(lowest > 0.3 * usual, "\(note.name ?? "") into step \(end)")
        }
    }

    /// The app fades the music in over the last bar, in 1.7 s, so that the tune is heard from its first note.
    @Test func `the tune waits for the fade-in`() throws {
        let bar = (Soundtrack.bars - 1) * Line.stepsInBar
        let entry = try #require(Line(velocity: 6, Soundtrack.melody).notes.first { $0.step >= bar })
        #expect(Soundtrack.time(entry.step) - Soundtrack.time(bar) > 1.7)
    }

    @Test func `the music leaves room for the effects`() throws {
        let music = try together()
        for side in [music.left, music.right] {
            #expect(try #require(side.map(abs).max()) < pow(10, -6.0 / 20))
            #expect(abs(side.reduce(0, +) / Double(side.count)) < 0.001)
        }
    }

    /// The end of the loop is one bar line among the others: no bigger step in the wave, no bigger change in loudness.
    @Test(arguments: ["music-calm", "music-duel"]) func `the loop has no seam`(name: String) throws {
        let music = try layer(name), count = music.left.count, window = 441
        for side in [music.left, music.right] {
            func jump(at frame: Int) -> Double { abs(side[frame % count] - side[(frame + count - 1) % count]) }
            let usual = (1...2000).map { jump(at: $0 * 1201) }.max() ?? 0
            #expect(jump(at: 0) <= usual)

            func power(from frame: Int) -> Double { (0..<window).reduce(1e-9) { $0 + pow(side[(frame + $1 + count) % count], 2) } }
            func change(at frame: Int) -> Double { abs(log(power(from: frame) / power(from: frame - window))) }
            let others = (1..<Soundtrack.bars).map { change(at: $0 * Self.barFrames) }
            #expect(try change(at: 0) <= #require(others.max()))
        }
    }

    @Test func `the music renders the same every time`() {
        for layer in Layer.all { #expect(layer.render() == Self.rendered[layer.name]) }
    }

    /// Fails when the score or an instrument changed and the files were not rendered again.
    @Test(arguments: ["music-calm", "music-duel"]) func `the app ships what the score renders`(name: String) throws {
        let package = URL(filePath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        let url = package.appending(path: "../../App/Resources/Sounds/\(name).m4a").standardizedFileURL
        let file = try AVAudioFile(forReading: url, commonFormat: .pcmFormatInt16, interleaved: true)
        let fresh = try layer(name).pcm
        try #require(Int(file.length) * 2 == fresh.count)
        #expect(file.fileFormat.settings[AVFormatIDKey] as? UInt32 == kAudioFormatAppleLossless)
        while file.framePosition < file.length {
            let part = try #require(AVAudioPCMBuffer(pcmFormat: file.processingFormat, frameCapacity: 1 << 16))
            try file.read(into: part)
            try #require(part.frameLength > 0)
            let shipped = UnsafeBufferPointer(start: part.int16ChannelData![0], count: Int(part.frameLength) * 2)
            let start = Int(file.framePosition) * 2 - shipped.count
            let drift = zip(shipped, fresh[start...]).map { abs(Int($0) - Int($1)) }.max()
            // Another system's math library may round the last bit differently.
            try #require(try #require(drift) <= 2)
        }
    }
}
