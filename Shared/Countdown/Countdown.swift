import ActivityKit
import AppIntents
import DuelCore
import Foundation

/// The countdown on the Lock Screen and in the Dynamic Island.
nonisolated struct CountdownAttributes: ActivityAttributes {
    struct ContentState: Codable, Hashable {
        /// A full timer ago, so a timer already part way through shows a bar that is too.
        var start: Date
        /// When the hit lands if the player stays in.
        var end: Date
        var pausedAt: Date?
        /// While paused: when the timer will be full again.
        var refillsAt: Date?
    }

    let look: SlimeLook
    let damage: Int
}

/// Only the app may start or change it: extensions can't see it. After it starts it runs by the
/// clock alone, so what it says has to stay true if the player leaves and nobody tells us.
nonisolated enum Countdown {
    static var isAllowed: Bool { ActivityAuthorizationInfo().areActivitiesEnabled }

    /// Stale ones are still on screen: that is what a countdown at 0:00 is.
    private static var shown: [Activity<CountdownAttributes>] {
        Activity<CountdownAttributes>.activities.filter { $0.activityState == .active || $0.activityState == .stale }
    }

    /// Starts the countdown, or sets the one on screen right.
    /// - isCorrection: leaves it gone if the player swiped it away.
    static func run(for timer: DamageTimer, look: SlimeLook, isCorrection: Bool = false, at now: Date = .now) async {
        guard timer.isIn else { return }
        let end = now + timer.secondsLeft(at: now)
        let state = CountdownAttributes.ContentState(start: end - Double(timer.rules.minutesPerHit) * 60, end: end)
        if let current = shown.first { return await current.update(ActivityContent(state: state, staleDate: end)) }
        guard isAllowed, !isCorrection else { return }
        // Never worth stopping the player for: the duel counts the same without it.
        _ = try? Activity.request(
            attributes: CountdownAttributes(look: look, damage: timer.rules.damagePerHit),
            content: ActivityContent(state: state, staleDate: end)
        )
    }

    /// Stops the clock but stays on screen: iOS also reports an app as closed when Control Center opens.
    static func pause(for timer: DamageTimer, at now: Date = .now) async {
        let refill = now + Double(timer.rules.cooldownMinutes) * 60
        // From the timer, not from the screen: the clock also ran while the player was elsewhere.
        let end = now + timer.secondsLeft(at: now)
        let state = CountdownAttributes.ContentState(
            start: end - Double(timer.rules.minutesPerHit) * 60, end: end, pausedAt: now, refillsAt: refill
        )
        for activity in shown {
            await activity.update(ActivityContent(state: state, staleDate: refill))
        }
    }

    static func end() async {
        for activity in Activity<CountdownAttributes>.activities {
            await activity.end(nil, dismissalPolicy: .immediate)
        }
    }
}

/// The button on the countdown. Runs in the app, in the background.
struct LeaveIntent: LiveActivityIntent {
    static let title: LocalizedStringResource = "I’m out"
    static let isDiscoverable = false

    func perform() async throws -> some IntentResult {
        Gate()?.leave()
        await Countdown.end()
        return .result()
    }
}
