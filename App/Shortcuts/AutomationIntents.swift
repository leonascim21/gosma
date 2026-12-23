import AppIntents
import DuelCore
import Foundation

// Shortcuts runs these when a chosen app opens or closes, once the player sets that up: see ShortcutsGuideView.

/// For the "Is Opened" automation.
struct AskBeforeOpeningIntent: LiveActivityIntent {
    static let title: LocalizedStringResource = "Ask before opening"
    static let description = IntentDescription("Asks whether you really want in, when an app that costs health opens.")
    static let supportedModes: IntentModes = [.background, .foreground(.dynamic)]

    func perform() async throws -> some IntentResult {
        guard let gate = Gate() else { return .result() }
        Automation.opened.markRun(in: gate.store)
        if gate.stepIn() {
            try gate.store.leaveKnock(.init())
            try await continueInForeground(alwaysConfirm: false)
        } else if let timer = gate.store.timer() {
            // Back from a glance at something else, which paused it.
            await Countdown.run(for: timer, look: gate.store.look)
        } else {
            await Countdown.end()
        }
        return .result()
    }
}

/// For the "Is Closed" automation.
struct PauseTimerIntent: LiveActivityIntent {
    static let title: LocalizedStringResource = "Pause the timer"
    static let description = IntentDescription("Tells Gosma you left an app that costs health.")
    static let supportedModes: IntentModes = .background

    func perform() async throws -> some IntentResult {
        guard let gate = Gate() else { return .result() }
        Automation.closed.markRun(in: gate.store)
        // Going straight from one chosen app to another, iOS may report the closing last.
        if let opened = Automation.opened.lastRun(in: gate.store), abs(opened.timeIntervalSinceNow) < 3 { return .result() }
        gate.stepOut()
        if let timer = gate.store.timer(), timer.pass != nil {
            await Countdown.pause(for: timer)
        } else {
            await Countdown.end() // A hit already ended this visit.
        }
        return .result()
    }
}

struct GosmaShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(
            intent: AskBeforeOpeningIntent(), phrases: ["Ask before opening with \(.applicationName)"],
            shortTitle: "Ask before opening", systemImageName: "hand.raised"
        )
        AppShortcut(
            intent: PauseTimerIntent(), phrases: ["Pause the \(.applicationName) timer"],
            shortTitle: "Pause the timer", systemImageName: "pause"
        )
    }
}

/// Remembers which automations have run, the only way to know they were set up.
nonisolated enum Automation: String, CaseIterable {
    case opened, closed

    private var file: String { "automation-\(rawValue)" }
    func markRun(in store: SharedStore) { try? store.saveFile(Data(Date.now.ISO8601Format().utf8), as: file) }
    func lastRun(in store: SharedStore) -> Date? {
        store.file(file).flatMap { try? Date(String(decoding: $0, as: UTF8.self), strategy: .iso8601) }
    }
}
