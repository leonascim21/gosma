import DuelCore
import Foundation
import os

// Sentences and formats shared by more than one screen.

extension Locale {
    /// The app only speaks American English, so its dates and durations do too, whatever the phone's region.
    static let unitedStates = Locale(identifier: "en_US")
}

extension Int {
    /// Minutes, short enough to skim: "45 min", "2h", "2h 30m".
    var asScreenTime: String {
        guard self >= 60 else { return "\(self) min" }
        let minutes = self % 60
        return minutes == 0 ? "\(self / 60)h" : "\(self / 60)h \(minutes)m"
    }

    /// The same for VoiceOver, which would read "2h 30m" letter by letter: "2 hours, 30 minutes".
    var asSpokenScreenTime: String {
        Duration.seconds(self * 60).formatted(
            .units(allowed: [.hours, .minutes], width: .wide).locale(.unitedStates)
        )
    }
}

extension Date {
    func ago(from now: Date) -> String {
        guard now.timeIntervalSince(self) >= 60 else { return "just now" }
        var style = Date.RelativeFormatStyle(presentation: .numeric, unitsStyle: .wide)
        style.locale = .unitedStates
        return style.format(self)
    }
}

extension Date {
    /// "3:42 PM", never earlier than the real time.
    var asClock: String { roundedUpToMinute.formatted(Date.FormatStyle(date: .omitted, time: .shortened, locale: .unitedStates)) }
}

extension DuelRules {
    /// What a hit costs, in one sentence.
    var price: String { "Every \(period ?? minutesPerHit.asScreenTime) in your apps costs \(damagePerHit) health." }
    var spokenPrice: String { "Every \(period ?? minutesPerHit.asSpokenScreenTime) in your apps costs \(damagePerHit) health." }
    /// How to get a fresh timer.
    var reset: String { "Stay out \(cooldownMinutes.asScreenTime) to reset the timer." }
    var spokenReset: String { "Stay out \(cooldownMinutes.asSpokenScreenTime) to reset the timer." }
    /// "Every hour" reads better than "every 1h".
    var period: String? { minutesPerHit == 60 ? "hour" : nil }

    /// How much it takes to lose: "10 hits and your slime is a puddle, 2h 30m in all."
    var total: String { knockout(after: minutesToKnockout.asScreenTime) }
    var spokenTotal: String { knockout(after: minutesToKnockout.asSpokenScreenTime) }
    private var minutesToKnockout: Int { hitsToKnockout * minutesPerHit }
    private func knockout(after time: String) -> String {
        "\(hitsToKnockout) \(hitsToKnockout == 1 ? "hit" : "hits") and your slime is a puddle, \(time) in all."
    }
}

extension DamageTimer {
    /// How to get the minutes already used back. Nil when there are none, or while the player is in.
    func refillAdvice(at now: Date) -> String? {
        refillsAt(from: now).map { "Stay out until \($0.asClock) and the timer refills." }
    }
}

extension DuelServiceError {
    var message: String {
        switch self {
        case .notSignedIn: "Sign in to iCloud in Settings to duel. It keeps you and your rival in sync."
        case .notFound: "We can’t find that duel. Check the code with your rival."
        case .alreadyTaken: "Someone else already accepted this invite. Ask for a new code."
        case .cannotJoinOwnDuel: "That’s your own code. Send it to the rival you want to beat."
        case .alreadyOver: "That duel is already over. Ask for a new code."
        case .offline: "You’re offline. Check your connection and try again."
        case .unknown: "Something went wrong on our end. Try again in a bit."
        }
    }

    /// Keeps the technical cause, which the player never sees.
    func logged() -> Self {
        Logger.app.error("Duel service: \(String(describing: self), privacy: .public)")
        return self
    }

    /// Shown under a running duel, where the player has nothing to fix but the connection.
    var syncMessage: String {
        switch self {
        case .notSignedIn: "Sign in to iCloud in Settings to see how your rival is doing."
        case .notFound: "This duel is no longer on iCloud. Give up to leave it."
        case .offline: "You’re offline. Your hits are saved."
        case .alreadyTaken, .cannotJoinOwnDuel, .alreadyOver, .unknown: "Couldn’t update. Your hits are saved."
        }
    }

    /// Shown while an invite is still open, before there is a duel or a rival.
    var waitingMessage: String {
        switch self {
        case .notSignedIn: "Sign in to iCloud in Settings to see when your rival accepts."
        case .notFound: "This invite no longer works. Cancel it and create a new one."
        case .offline: "You’re offline. We’ll check again when you’re back."
        case .alreadyTaken, .cannotJoinOwnDuel, .alreadyOver, .unknown: "Couldn’t check for your rival. We’ll try again soon."
        }
    }
}
