import AVFAudio
import os

/// Plays the bundled sounds. On a queue of its own: starting the audio hardware can take a tenth of a second,
/// which the main thread doesn't have in the middle of a jump.
actor SoundPlayer {
    /// The engine and what is plugged into it.
    private struct Stage {
        struct Voice {
            let player = AVAudioPlayerNode()
            let pitch = AVAudioUnitVarispeed()
        }

        let engine = AVAudioEngine()
        /// Enough for a knockout's tail, a motif and an impatient finger at once.
        let voices = (0..<8).map { _ in Voice() }

        init() {
            for voice in voices {
                engine.attach(voice.player)
                engine.attach(voice.pitch)
                engine.connect(voice.player, to: voice.pitch, format: SoundPlayer.format)
                engine.connect(voice.pitch, to: engine.mainMixerNode, format: SoundPlayer.format)
            }
        }
    }

    private static let format = AVAudioFormat(standardFormatWithSampleRate: 44_100, channels: 1)!
    /// How long the hardware stays on with nothing to play. Longer than any sound.
    private static let patience = Duration.seconds(4)

    private let queue = DispatchSerialQueue(label: "com.leonascim.gosma.sounds", qos: .userInteractive)
    nonisolated var unownedExecutor: UnownedSerialExecutor { queue.asUnownedSerialExecutor() }

    private var stage: Stage?
    private var takes: [Sound: [AVAudioPCMBuffer]] = [:]
    private var lastTake: [Sound: Int] = [:]
    private var nextVoice = 0
    private var idling: Task<Void, Never>?

    /// Loads the sounds and starts the hardware, so that the next one is on time.
    nonisolated func prepare() { onQueue { _ = $0.wake() } }

    nonisolated func play(_ sound: Sound, volume: Double) { onQueue { $0.start(sound, volume: Float(volume)) } }

    /// Silence, at once, and nothing left running.
    nonisolated func rest() { onQueue { $0.stop() } }

    // MARK: On the queue

    private nonisolated func onQueue(_ work: @escaping @Sendable (isolated SoundPlayer) -> Void) {
        queue.async { self.assumeIsolated(work) }
    }

    private func start(_ sound: Sound, volume: Float) {
        guard let stage = wake(), let take = pick(sound) else { return }
        let voice = stage.voices[nextVoice]
        nextVoice = (nextVoice + 1) % stage.voices.count
        voice.player.volume = sound.isTune ? volume : volume * .random(in: 0.88...1)
        voice.pitch.rate = sound.isTune ? 1 : .random(in: 0.96...1.04)
        voice.player.scheduleBuffer(take, at: nil, options: .interrupts)
    }

    /// Any take but the last one.
    private func pick(_ sound: Sound) -> AVAudioPCMBuffer? {
        guard let takes = takes[sound] else { return nil }
        let fresh = takes.indices.filter { takes.count == 1 || $0 != lastTake[sound] }
        guard let index = fresh.randomElement() else { return nil }
        lastTake[sound] = index
        return takes[index]
    }

    /// Nil when iOS won't let the app play now, as during a call. Whatever stopped the engine (a call, new
    /// headphones, resting), the next sound starts it again from here.
    private func wake() -> Stage? {
        if takes.isEmpty { load() }
        do {
            if stage?.engine.isRunning != true {
                let session = AVAudioSession.sharedInstance()
                // Mixes with the player's music, and keeps quiet when the phone does.
                try session.setCategory(.ambient)
                try session.setActive(true)
                let stage = stage ?? Stage()
                self.stage = stage
                try stage.engine.start()
                // From here on they play whatever they are given.
                for voice in stage.voices {
                    voice.player.stop()
                    if #available(iOS 27, *) {
                        try voice.player.playAudio()
                    } else {
                        // New headphones can stop the engine at any moment. This one can't throw: it would crash.
                        guard stage.engine.isRunning else { return nil }
                        voice.player.play()
                    }
                }
            }
        } catch {
            Logger.app.error("Couldn't start the sound: \(error)")
            stage?.engine.stop()
            return nil
        }
        idling?.cancel()
        idling = Task {
            try? await Task.sleep(for: Self.patience)
            if !Task.isCancelled { stage?.engine.pause() }
        }
        return stage
    }

    private func stop() {
        idling?.cancel()
        guard let stage else { return }
        for voice in stage.voices { voice.player.stop() }
        stage.engine.stop()
        try? AVAudioSession.sharedInstance().setActive(false)
    }

    // MARK: Loading

    /// Once, before the first sound.
    private func load() {
        for sound in Sound.allCases { takes[sound] = sound.files.compactMap(Self.buffer) }
        let center = NotificationCenter.default
        center.addObserver(forName: AVAudioSession.interruptionNotification, object: nil, queue: nil) { [weak self] note in
            let type = note.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt
            if type == AVAudioSession.InterruptionType.began.rawValue { self?.rest() }
        }
        // Whatever was made before a reset is dead.
        center.addObserver(forName: AVAudioSession.mediaServicesWereResetNotification, object: nil, queue: nil) { [weak self] _ in
            self?.onQueue { $0.stage = nil }
        }
    }

    private static func buffer(_ name: String) -> AVAudioPCMBuffer? {
        do {
            guard let url = Bundle.main.url(forResource: name, withExtension: "wav") else { throw CocoaError(.fileNoSuchFile) }
            let file = try AVAudioFile(forReading: url)
            // The player takes nothing else, and says so by crashing.
            guard file.processingFormat == format,
                  let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(file.length))
            else { throw CocoaError(.fileReadCorruptFile) }
            try file.read(into: buffer)
            return buffer
        } catch {
            Logger.app.error("No sound “\(name)”: \(error)")
            return nil
        }
    }
}
