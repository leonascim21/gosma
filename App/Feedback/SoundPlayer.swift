import AVFAudio
import os

/// Plays the bundled sounds and the music. On a queue of its own: starting the audio hardware can take a tenth of
/// a second, which the main thread doesn't have in the middle of a jump.
///
/// One engine for both: while the music plays the hardware is on anyway, so no other sound ever waits for it.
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
        private var music: AVAudioSourceNode?

        init() {
            for voice in voices {
                engine.attach(voice.player)
                engine.attach(voice.pitch)
                engine.connect(voice.player, to: voice.pitch, format: SoundPlayer.format)
                engine.connect(voice.pitch, to: engine.mainMixerNode, format: SoundPlayer.format)
            }
        }

        mutating func add(_ soundtrack: Soundtrack) {
            guard music == nil else { return }
            soundtrack.level.drop()
            let node = soundtrack.makeNode()
            engine.attach(node)
            engine.connect(node, to: engine.mainMixerNode, format: soundtrack.format)
            music = node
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

    /// Nil until the first screen with music.
    private var soundtrack: Soundtrack?
    private var loading: Task<Void, Never>?
    /// What the screen asks for. What plays is up to iOS and to whatever else the player listens to.
    private var music = Music.silent
    private var musicVolume = 1.0
    private var isMusicPlaying = false
    private var isOthersTurn = false
    /// The headphones are gone. What was private must not go on out loud.
    private var isUnplugged = false
    private var lookingAgain: Task<Void, Never>?
    private var room = (volume: 1.0, until: ContinuousClock.now)
    private var makingRoom: Task<Void, Never>?

    /// Gets the sounds from disk, once, without touching the hardware.
    nonisolated func load() { onQueue { $0.loadSounds() } }

    /// Starts the hardware, so that the next sound is on time.
    nonisolated func prepare() { onQueue { _ = $0.wake() } }

    nonisolated func play(_ sound: Sound, volume: Double) { onQueue { $0.start(sound, volume: Float(volume)) } }

    /// From now on, until told otherwise.
    nonisolated func play(_ music: Music, volume: Double) {
        onQueue { player in
            // After a silence it starts afresh: the player came back, or switched it on.
            if player.music == .silent { player.isUnplugged = false }
            player.music = music
            player.musicVolume = volume
            player.updateMusic()
        }
    }

    /// Cuts off every sound but the music.
    nonisolated func hushSounds() {
        onQueue { player in player.stage?.voices.forEach { $0.player.volume = 0 } }
    }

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
        if let room = sound.roomInMusic { makeRoom(room, for: .seconds(Double(take.frameLength) / Self.format.sampleRate)) }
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
        loadSounds()
        do {
            if stage?.engine.isRunning != true {
                let session = AVAudioSession.sharedInstance()
                // Mixes with the player's music, and keeps quiet when the phone does.
                try session.setCategory(.ambient)
                try session.setActive(true)
                let stage = stage ?? Stage()
                self.stage = stage
                soundtrack?.level.drop()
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
        idle()
        return stage
    }

    private func idle() {
        idling?.cancel()
        idling = Task {
            try? await Task.sleep(for: Self.patience)
            if !Task.isCancelled, !isMusicPlaying { stage?.engine.pause() }
        }
    }

    private func stop() {
        hushMusic()
        idling?.cancel()
        guard let stage else { return }
        for voice in stage.voices { voice.player.stop() }
        stage.engine.stop()
        try? AVAudioSession.sharedInstance().setActive(false)
    }

    // MARK: Music

    /// Brings what plays in line with what the screen asks for, and with what iOS allows. Safe to call at any time.
    private func updateMusic() {
        lookingAgain?.cancel()
        guard music != .silent, !isUnplugged else { return hushMusic() }
        guard let soundtrack else { return loadMusic() }
        if !isMusicPlaying {
            let session = AVAudioSession.sharedInstance()
            isOthersTurn = session.secondaryAudioShouldBeSilencedHint || session.isOtherAudioPlaying
        }
        guard !isOthersTurn, wake() != nil else {
            hushMusic()
            // iOS doesn't always say when the way is clear.
            return lookAgain(in: .seconds(5))
        }
        stage?.add(soundtrack)
        isMusicPlaying = true
        soundtrack.level.glide(to: musicVolume, in: 2)
        soundtrack.duel.glide(to: music == .duel ? 1 : 0, in: 1.5)
    }

    private func hushMusic() {
        guard isMusicPlaying else { return }
        isMusicPlaying = false
        soundtrack?.level.glide(to: 0, in: 0.5)
        idle()
    }

    private func lookAgain(in delay: Duration) {
        lookingAgain?.cancel()
        lookingAgain = Task {
            try? await Task.sleep(for: delay)
            if !Task.isCancelled { updateMusic() }
        }
    }

    /// Steps back at once and returns slowly. A smaller sound never cuts short the room a bigger one was given.
    private func makeRoom(_ volume: Double, for time: Duration) {
        guard let soundtrack else { return }
        let now = ContinuousClock.now
        let end = max(room.until, now + time)
        room = (room.until > now ? min(room.volume, volume) : volume, end)
        soundtrack.room.glide(to: room.volume, in: 0.12)
        makingRoom?.cancel()
        makingRoom = Task {
            try? await Task.sleep(until: end, clock: .continuous)
            if !Task.isCancelled { soundtrack.room.glide(to: 1, in: 2.5) }
        }
    }

    // MARK: Loading

    /// Once, and not on the queue: it takes too long for a sound to wait behind it.
    private func loadMusic() {
        guard loading == nil else { return }
        loading = Task(priority: .utility) {
            soundtrack = await Soundtrack.load()
            updateMusic()
        }
    }

    /// Once, before the first sound.
    private func loadSounds() {
        guard takes.isEmpty else { return }
        for sound in Sound.allCases { takes[sound] = sound.files.compactMap(Self.buffer) }
        listen()
    }

    private func listen() {
        let center = NotificationCenter.default
        center.addObserver(forName: AVAudioSession.interruptionNotification, object: nil, queue: nil) { [weak self] note in
            let type = note.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt
            let isBeginning = type == AVAudioSession.InterruptionType.began.rawValue
            self?.onQueue { player in
                guard isBeginning else { return player.updateMusic() }
                player.stop()
                // iOS doesn't promise to say when it's over.
                player.lookAgain(in: .seconds(5))
            }
        }
        // The player started or stopped listening to something of their own.
        center.addObserver(forName: AVAudioSession.silenceSecondaryAudioHintNotification, object: nil, queue: nil) { [weak self] note in
            let type = note.userInfo?[AVAudioSessionSilenceSecondaryAudioHintTypeKey] as? UInt
            let isBeginning = type == AVAudioSession.SilenceSecondaryAudioHintType.begin.rawValue
            self?.onQueue { player in
                player.isOthersTurn = isBeginning
                player.updateMusic()
            }
        }
        center.addObserver(forName: AVAudioSession.routeChangeNotification, object: nil, queue: nil) { [weak self] note in
            let reason = (note.userInfo?[AVAudioSessionRouteChangeReasonKey] as? UInt).flatMap(AVAudioSession.RouteChangeReason.init)
            guard reason == .oldDeviceUnavailable || reason == .newDeviceAvailable else { return }
            self?.onQueue { player in
                player.isUnplugged = reason == .oldDeviceUnavailable
                player.lookAgain(in: player.isUnplugged ? .zero : .milliseconds(500))
            }
        }
        // New headphones stop the engine. Other sounds start it again by themselves; the music has to be told. After
        // a moment, because these come in bunches.
        center.addObserver(forName: .AVAudioEngineConfigurationChange, object: nil, queue: nil) { [weak self] _ in
            self?.onQueue { $0.lookAgain(in: .milliseconds(500)) }
        }
        // Whatever was made before a reset is dead.
        center.addObserver(forName: AVAudioSession.mediaServicesWereResetNotification, object: nil, queue: nil) { [weak self] _ in
            self?.onQueue { player in
                player.stage = nil
                player.lookAgain(in: .milliseconds(500))
            }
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
