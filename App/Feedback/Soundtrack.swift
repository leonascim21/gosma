import AVFAudio
import Synchronization
import os

/// The two layers of the music, mixed as they play. One position serves both, so they can't drift apart, and it
/// wraps on the exact sample. It only moves while there is something to hear: after a silence the music goes on
/// from where it was.
///
/// Samples stay 16-bit, which is half the memory the engine would take for them.
nonisolated final class Soundtrack: @unchecked Sendable {
    let format: AVAudioFormat
    /// The whole soundtrack.
    let level = Fader()
    /// What a duel adds to it.
    let duel = Fader()
    /// Makes room for sounds that matter more.
    let room = Fader(at: 1)

    private let calmLayer: AVAudioPCMBuffer
    private let duelLayer: AVAudioPCMBuffer?
    /// Only for the audio thread.
    private var position: Int

    init(calm: AVAudioPCMBuffer, duel: AVAudioPCMBuffer?) {
        format = AVAudioFormat(standardFormatWithSampleRate: calm.format.sampleRate, channels: 2)!
        calmLayer = calm
        duelLayer = duel
        // The last of the 24 bars only leads back to the tune, so the fade-in is over when that begins.
        position = Int(calm.frameLength) / 24 * 23
    }

    func makeNode() -> AVAudioSourceNode {
        AVAudioSourceNode(format: format) { @Sendable [self] isSilence, _, frames, output in
            isSilence.pointee = ObjCBool(!render(Int(frames), into: UnsafeMutableAudioBufferListPointer(output)))
            return noErr
        }
    }

    /// Runs on the audio thread, where nothing may wait or allocate. False when there was nothing to hear.
    private func render(_ frames: Int, into output: UnsafeMutableAudioBufferListPointer) -> Bool {
        let level = level.move(by: frames)
        guard level.from > 0 || level.to > 0,
              let left = output[0].mData?.assumingMemoryBound(to: Float.self),
              let right = output[1].mData?.assumingMemoryBound(to: Float.self),
              let calmSamples = calmLayer.int16ChannelData?[0]
        else {
            for buffer in output { memset(buffer.mData, 0, Int(buffer.mDataByteSize)) }
            return false
        }
        let room = room.move(by: frames), duel = duel.move(by: frames)
        let duelSamples = duelLayer?.int16ChannelData?[0] ?? calmSamples
        let hasDuel = duelLayer != nil

        // From 16 bits to the engine's -1...1. In a straight line from one end of the stretch to the other.
        var calmVolume = level.from * room.from / 32_768
        var duelVolume = hasDuel ? calmVolume * duel.from : 0
        let calmEnd = level.to * room.to / 32_768
        let calmStep = (calmEnd - calmVolume) / Float(frames)
        let duelStep = ((hasDuel ? calmEnd * duel.to : 0) - duelVolume) / Float(frames)

        let end = 2 * Int(calmLayer.frameLength)
        var sample = 2 * position
        var frame = 0
        while frame < frames {
            left[frame] = Float(calmSamples[sample]) * calmVolume + Float(duelSamples[sample]) * duelVolume
            right[frame] = Float(calmSamples[sample + 1]) * calmVolume + Float(duelSamples[sample + 1]) * duelVolume
            calmVolume += calmStep
            duelVolume += duelStep
            sample += 2
            if sample == end { sample = 0 }
            frame += 1
        }
        position = sample / 2
        return true
    }
}

/// A volume that glides to where it is told to go, so that it never crackles.
nonisolated final class Fader: @unchecked Sendable {
    /// Where to go and how far with each frame: two floats in one word, so that the audio thread never sees half
    /// a change.
    private let goal: Atomic<UInt64>
    /// The square root of the volume: ears hear a straight line as a rush at the quiet end. Only for the audio thread.
    private var position: Float

    init(at volume: Float = 0) {
        position = volume.squareRoot()
        goal = Atomic(Self.pack(position, 0))
    }

    /// - seconds: how long the whole way from silence to full volume takes. Shorter ways take less.
    func glide(to volume: Double, in seconds: Double) {
        goal.store(Self.pack(Float(volume.squareRoot()), Float(1 / (seconds * 44_100))), ordering: .relaxed)
    }

    /// Starts over from silence. Only while the engine is off.
    func drop() { position = 0 }

    /// Moves along, and returns the volume at either end of the way.
    fileprivate func move(by frames: Int) -> (from: Float, to: Float) {
        let goal = goal.load(ordering: .relaxed)
        let target = Float(bitPattern: UInt32(truncatingIfNeeded: goal >> 32))
        let reach = Float(bitPattern: UInt32(truncatingIfNeeded: goal)) * Float(frames)
        let start = position
        position += min(max(target - start, -reach), reach)
        return (start * start, position * position)
    }

    private static func pack(_ target: Float, _ step: Float) -> UInt64 {
        UInt64(target.bitPattern) << 32 | UInt64(step.bitPattern)
    }
}

// MARK: - Loading

nonisolated extension Soundtrack {
    /// Nil without the calm layer. Without the duel layer, or with one that doesn't fit, duels just sound calm.
    @concurrent static func load() async -> Soundtrack? {
        guard let calm = layer("music-calm") else { return nil }
        let duel = layer("music-duel")
        guard duel == nil || (duel?.frameLength == calm.frameLength && duel?.format == calm.format) else {
            Logger.app.error("The layers of the music don't match")
            return Soundtrack(calm: calm, duel: nil)
        }
        return Soundtrack(calm: calm, duel: duel)
    }

    private static func layer(_ name: String) -> AVAudioPCMBuffer? {
        do {
            guard let url = Bundle.main.url(forResource: name, withExtension: "m4a") else { throw CocoaError(.fileNoSuchFile) }
            return try layer(at: url)
        } catch {
            Logger.app.error("No music “\(name)”: \(error)")
            return nil
        }
    }

    static func layer(at url: URL) throws -> AVAudioPCMBuffer {
        let file = try AVAudioFile(forReading: url, commonFormat: .pcmFormatInt16, interleaved: true)
        guard file.processingFormat.channelCount == 2, file.length > 0,
              let buffer = AVAudioPCMBuffer(pcmFormat: file.processingFormat, frameCapacity: AVAudioFrameCount(file.length))
        else { throw CocoaError(.fileReadCorruptFile) }
        try file.read(into: buffer)
        // A layer cut short would loop in the wrong place.
        guard buffer.frameLength == buffer.frameCapacity else { throw CocoaError(.fileReadCorruptFile) }
        return buffer
    }
}
