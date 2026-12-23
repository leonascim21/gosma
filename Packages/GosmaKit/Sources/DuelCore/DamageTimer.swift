import Foundation

/// The countdown to a player's next hit, shared by the app and its extensions through the App Group.
///
/// The chosen apps are blocked until the player opens a **pass**. Inside a pass, iOS reports every
/// minute of real use as a **mark**, and only marks move the timer. iOS never says when someone
/// leaves an app, so a pass ends when the marks stop coming, when the player says so, or with a hit.
///
/// Players who set up our Shortcuts automations also tell us when they open and close an app.
///
/// Between passes the timer keeps its place. It is full again only after `cooldownMinutes` away.
public struct DamageTimer: Codable, Hashable, Sendable {
    public struct Pass: Codable, Hashable, Sendable {
        /// New each time iOS starts counting from zero, so late callbacks of an old count are ignored.
        public let id: String
        public internal(set) var openedAt: Date
        /// Marks to ask iOS for: one per minute, and the last one is the hit.
        public let minutesToHit: Int
        /// Seconds of use brought in from earlier visits, so the first mark comes that much sooner.
        public let carried: TimeInterval
        /// The day's last mark, as iOS numbers them.
        var lastMark = 0
        var lastMarkAt: Date?
        /// The earliest the last mark can really have been reached, as opposed to reported.
        var reachedAt: Date?
        /// Minutes counted in this pass. Differs from `lastMark` after midnight, when iOS starts over.
        var minutes = 0
        /// Without another mark by then, the player is gone.
        public internal(set) var expiresAt: Date
        /// When iOS was last asked to wake us up to look.
        public internal(set) var nextCheck: Date
        /// When a Shortcuts automation said the player closed the app. Only a hint: iOS also says so
        /// when Control Center opens.
        public internal(set) var steppedOutAt: Date?
        /// The timer's `lastUse` before this pass, in case nobody goes in.
        var previousUse: Date?
        var restarts = 0

        init(openedAt: Date, minutesToHit: Int, carried: TimeInterval = 0, restarts: Int = 0) {
            id = String(UUID().uuidString.prefix(8))
            self.openedAt = openedAt
            self.minutesToHit = minutesToHit
            self.carried = carried
            self.restarts = restarts
            expiresAt = openedAt + DamageTimer.minute + DamageTimer.grace
            nextCheck = expiresAt
        }

        /// How far into the next minute the player is. The next mark, not this, is what completes it.
        func partialMinute(at now: Date) -> TimeInterval {
            // From when the mark was reported, not `reachedAt`: any doubt is the player's to keep.
            let start = lastMarkAt ?? openedAt - carried
            return min(max((steppedOutAt ?? now).timeIntervalSince(start), 0), DamageTimer.minute - 1)
        }
    }

    public enum Reaction: Hashable, Sendable {
        case ignored
        case counted
        /// iOS reported use that can't have happened. It won't repeat that mark today, so counting
        /// has to start over: see `restartPass(at:)`.
        case falseMark
        /// The player was away for a whole cooldown and nobody noticed. The pass is over.
        case expired
        /// The pass is over, and the timer is full again.
        case hit(Hit)
    }

    public enum Check: Hashable, Sendable {
        case nothing
        /// Still in there. Look again at this time.
        case later(Date)
        /// The pass is over.
        case expired
    }

    static let minute: TimeInterval = 60
    /// How long the player can be out before the apps are blocked again.
    public static let grace: TimeInterval = 3 * minute
    /// iOS may deliver a mark slightly early.
    static let earliness: TimeInterval = 10
    /// Or the one before it late, which makes the next look early.
    static let lateness: TimeInterval = 60
    static let maxRestarts = 2
    /// Back this soon after closing the app, nobody is asked again.
    static let glance: TimeInterval = 30

    public let duelID: String
    public let rules: DuelRules
    /// Whole minutes used since the timer was last full.
    public private(set) var minutesUsed = 0
    /// Seconds used on top of that. Without them, visits under a minute would never cost anything.
    private var carried: TimeInterval = 0
    /// The last time we know the player was in, or going in.
    public private(set) var lastUse: Date?
    public private(set) var pass: Pass?

    public init(duelID: String, rules: DuelRules) {
        self.duelID = duelID
        self.rules = rules
    }

    // MARK: Reading

    /// Whether the player is inside the chosen apps, as far as we know.
    public var isIn: Bool { pass != nil && pass?.steppedOutAt == nil }

    /// Use left until the next hit.
    public func secondsLeft(at now: Date) -> TimeInterval {
        let full = Double(rules.minutesPerHit) * Self.minute
        guard !isRefilled(at: now) else { return full }
        return full - Double(minutesUsed) * Self.minute - (pass?.partialMinute(at: now) ?? carried)
    }

    /// The same in minutes, rounded up.
    public func minutesLeft(at now: Date) -> Int { Int((secondsLeft(at: now) / Self.minute).rounded(.up)) }

    /// When a timer that is part way through will be full again. Nil if it already is, or while someone is in.
    public func refillsAt(from now: Date) -> Date? {
        guard !isIn, minutesUsed > 0, let lastUse, !isRefilled(at: now) else { return nil }
        return min(lastUse, now) + cooldown
    }

    private var cooldown: TimeInterval { Double(rules.cooldownMinutes) * Self.minute }

    private func isRefilled(at now: Date) -> Bool {
        guard let lastUse else { return true }
        return now.timeIntervalSince(lastUse) >= cooldown
    }

    // MARK: Going in and out

    /// The player confirmed they want in. Opening counts as use, so peeking in never helps the cooldown.
    @discardableResult
    public mutating func openPass(at now: Date) -> Pass {
        endPass(at: now)
        if isRefilled(at: now) { (minutesUsed, carried) = (0, 0) }
        var pass = Pass(openedAt: now, minutesToHit: rules.minutesPerHit - minutesUsed, carried: carried)
        pass.previousUse = lastUse
        self.pass = pass
        lastUse = now
        return pass
    }

    /// The player said they are out.
    /// - wentIn: false if they turned around at the door, which costs nothing.
    public mutating func leave(at now: Date, wentIn: Bool = true) {
        guard let pass else { return }
        if !wentIn {
            lastUse = pass.previousUse
            self.pass = nil
            return
        }
        if pass.steppedOutAt == nil, now <= pass.expiresAt { lastUse = now }
        endPass(at: now)
    }

    /// Keeps the seconds of the minute under way, when we know them: once a pass has run out,
    /// only Shortcuts can tell when the player left.
    private mutating func endPass(at now: Date) {
        guard let pass else { return }
        if pass.steppedOutAt != nil || now <= pass.expiresAt { carried = pass.partialMinute(at: now) }
        self.pass = nil
    }

    // MARK: What Shortcuts reports

    /// A chosen app was opened. Returns whether the player has to confirm.
    public mutating func stepIn(at now: Date) -> Bool {
        guard let pass else { return true }
        guard now <= pass.expiresAt else {
            endPass(at: now)
            return true
        }
        guard let out = pass.steppedOutAt else { return false }
        guard abs(now.timeIntervalSince(out)) <= Self.glance else {
            endPass(at: now)
            return true
        }
        self.pass?.steppedOutAt = nil
        return false
    }

    /// A chosen app was closed. The pass stays open for a moment, in case it was only a glance elsewhere.
    public mutating func stepOut(at now: Date) {
        guard pass != nil else { return }
        lastUse = now
        pass?.steppedOutAt = now
    }

    /// The same visit, counted again from zero after a false mark. Nil when iOS keeps misfiring:
    /// the pass then expires by itself instead of restarting forever.
    public mutating func restartPass(at now: Date) -> Pass? {
        guard let old = pass, old.restarts < Self.maxRestarts else { return nil }
        carried = 0
        var fresh = Pass(openedAt: now, minutesToHit: rules.minutesPerHit - minutesUsed, restarts: old.restarts + 1)
        fresh.previousUse = old.previousUse
        pass = fresh
        return fresh
    }

    // MARK: What iOS reports

    /// The chosen apps were used for `mark` minutes, counted from the start of the pass or of the day.
    public mutating func reach(_ mark: Int, passID: String, at now: Date, calendar: Calendar = .current) -> Reaction {
        guard var pass, pass.id == passID, 1...pass.minutesToHit ~= mark else { return .ignored }

        let previous = pass.lastMarkAt ?? pass.openedAt
        let new: Int
        if mark > pass.lastMark {
            new = mark - pass.lastMark
        } else if !calendar.isDate(previous, inSameDayAs: now) {
            new = mark // iOS starts over at midnight.
        } else {
            return .ignored // The same callback again.
        }

        if now >= previous {
            // Nobody can use an app for five minutes in two minutes of clock time.
            let used = Double(pass.minutes + new) * Self.minute - pass.carried
            let due = (pass.reachedAt ?? pass.openedAt - pass.carried) + Double(new) * Self.minute
            guard used <= now.timeIntervalSince(pass.openedAt) + Self.earliness, due <= now + Self.earliness else { return .falseMark }
            // One late callback is normal. Lateness is forgiven once per wait, or a burst of false marks would use it over and over.
            pass.reachedAt = max(due, now - Self.lateness)
        } else {
            // The clock was turned back, so it can't vouch for more than a minute.
            guard new == 1 else { return .falseMark }
            pass.openedAt = now - Double(pass.minutes + new) * Self.minute
            pass.reachedAt = now
        }

        // Away for a whole cooldown with the pass still open: iOS never woke us up to end it.
        let wasAway = lastUse.map { now - Double(new) * Self.minute >= $0 + cooldown } ?? false
        minutesUsed = min((wasAway ? 0 : minutesUsed) + new, rules.minutesPerHit)
        carried = 0
        lastUse = now
        pass.lastMark = mark
        pass.lastMarkAt = now
        pass.minutes += new
        // A mark this long after they "left" says they didn't. A sooner one may just be late.
        if let out = pass.steppedOutAt, now.timeIntervalSince(out) >= Self.minute { pass.steppedOutAt = nil }
        pass.expiresAt = now + Self.minute + Self.grace

        if minutesUsed == rules.minutesPerHit {
            minutesUsed = 0
            self.pass = nil
            return .hit(Hit(id: pass.id, date: now, damage: rules.damagePerHit))
        }
        self.pass = wasAway ? nil : pass
        return wasAway ? .expired : .counted
    }

    /// iOS woke us up, perhaps for something else: it also calls when a check is replaced.
    public mutating func check(at now: Date) -> Check {
        guard var pass, now + Self.earliness >= pass.nextCheck || now < pass.openedAt else { return .nothing }
        // The clock was turned back: wait as long as it takes from here.
        if now < pass.openedAt { pass.expiresAt = min(pass.expiresAt, now + Self.minute + Self.grace) }
        guard now + Self.earliness < pass.expiresAt else {
            // `earliness` can bring us here a moment before the time.
            endPass(at: max(now, pass.expiresAt + 1))
            return .expired
        }
        guard pass.nextCheck != pass.expiresAt else { return .nothing }
        pass.nextCheck = pass.expiresAt
        self.pass = pass
        return .later(pass.expiresAt)
    }
}

public extension Date {
    /// For showing a time without its seconds: whoever comes back at that minute isn't too early.
    var roundedUpToMinute: Date { Date(timeIntervalSinceReferenceDate: (timeIntervalSinceReferenceDate / 60).rounded(.up) * 60) }
}
