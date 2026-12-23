import CoreHaptics
import os

/// Plays haptic patterns. On a queue of its own, like `SoundPlayer`: starting the engine takes a moment.
actor HapticPlayer {
    private let queue = DispatchSerialQueue(label: "com.leonascim.gosma.haptics", qos: .userInteractive)
    nonisolated var unownedExecutor: UnownedSerialExecutor { queue.asUnownedSerialExecutor() }

    private var engine: CHHapticEngine?
    private var isRunning = false
    private var breath: [any CHHapticPatternPlayer] = []

    nonisolated func prepare() { onQueue { _ = $0.start(nil) } }

    nonisolated func play(_ haptic: Haptic) { onQueue { _ = $0.start(haptic) } }

    nonisolated func breathe() { onQueue { $0.breath = $0.start(.breath) } }

    nonisolated func stopBreathing() {
        onQueue { player in
            for swell in player.breath { try? swell.stop(atTime: CHHapticTimeImmediate) }
            player.breath = []
        }
    }

    nonisolated func rest() {
        onQueue { player in
            player.engine?.stop()
            player.isRunning = false
            player.breath = []
        }
    }

    // MARK: On the queue

    private nonisolated func onQueue(_ work: @escaping @Sendable (isolated HapticPlayer) -> Void) {
        queue.async { self.assumeIsolated(work) }
    }

    /// Returns what is now playing.
    private func start(_ haptic: Haptic?) -> [any CHHapticPatternPlayer] {
        guard CHHapticEngine.capabilitiesForHardware().supportsHaptics else { return [] }
        do {
            let engine = try engine ?? makeEngine()
            if !isRunning {
                try engine.start()
                isRunning = true
            }
            let players = try haptic?.patterns().map(engine.makePlayer) ?? []
            for player in players { try player.start(atTime: CHHapticTimeImmediate) }
            return players
        } catch {
            isRunning = false
            Logger.app.error("Couldn't play a haptic: \(error)")
            return []
        }
    }

    private func makeEngine() throws -> CHHapticEngine {
        let engine = try CHHapticEngine()
        engine.playsHapticsOnly = true
        engine.isAutoShutdownEnabled = true
        // Stopped by iOS or reset, either way the next haptic starts it again. Players are never kept for later.
        engine.stoppedHandler = { @Sendable [weak self] _ in self?.onQueue { $0.isRunning = false } }
        engine.resetHandler = { @Sendable [weak self] in self?.onQueue { $0.isRunning = false } }
        self.engine = engine
        return engine
    }
}
