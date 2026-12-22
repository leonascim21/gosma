import Foundation

/// What the app hands to the monitor extension through the App Group.
public struct MonitorConfig: Codable, Hashable, Sendable {
    public let duelID: String
    /// New on every (re)start: iOS counts usage from zero again, so hit ids must not collide.
    public let sessionID: String
    public let startedAt: Date
    public let rules: DuelRules
    /// True when the extension started this session to recover from false marks.
    public private(set) var isRecovery = false

    public init(duelID: String, sessionID: String = String(UUID().uuidString.prefix(8)), startedAt: Date, rules: DuelRules) {
        self.duelID = duelID
        self.sessionID = sessionID
        self.startedAt = startedAt
        self.rules = rules
    }

    /// The session to count with after a false mark. Nil right after another recovery: if iOS keeps
    /// misfiring, restarting each time would loop.
    public func recovered(at now: Date) -> MonitorConfig? {
        guard !isRecovery || now.timeIntervalSince(startedAt) >= 10 * 60 else { return nil }
        var fresh = MonitorConfig(duelID: duelID, startedAt: now, rules: rules)
        fresh.isRecovery = true
        return fresh
    }

    /// Usage marks to watch each day: 1 × minutesPerHit, 2 × minutesPerHit…
    /// Stops at the knockout or at the end of the day, whichever comes first.
    public var dailyThresholds: [Int] {
        let perDay = (24 * 60 - 1) / rules.minutesPerHit
        return Array(1...max(1, min(rules.hitsToKnockout, perDay)))
    }
}

public enum HitRecorder {
    /// iOS may deliver one callback slightly early, or the one before it slightly late.
    static let tolerance: TimeInterval = 60

    /// New hits caused by reaching the `index`-th usage mark of the day. `existing` must be in the
    /// order it was recorded.
    ///
    /// - iOS 26 is known to fire marks nobody reached, even with the phone idle. Nobody can use an
    ///   app for 30 minutes in 5 minutes of clock time, so impossible marks are dropped.
    /// - Reaching mark 3 after mark 1 proves mark 2, so skipped callbacks are recovered, as far as
    ///   the clock allows. The day's first callback has nothing before it to back it up: it costs
    ///   one hit, whatever its mark.
    /// - iOS's count only ever starts over at 1. A mark above the last one therefore continues the
    ///   same count, even if a new time zone made it another day here.
    public static func newHits(
        reaching index: Int, at now: Date, config: MonitorConfig,
        existing: [Hit], calendar: Calendar = .current
    ) -> [Hit] {
        /// Marks that fit between `date` and now, or nil if the clock was turned back since.
        func marksPossible(since date: Date) -> Int? {
            let elapsed = now.timeIntervalSince(date) + tolerance
            return elapsed < 0 ? nil : Int(elapsed / TimeInterval(config.rules.minutesPerHit * 60))
        }
        let today = calendar.startOfDay(for: now)
        guard index >= 1,
              index <= marksPossible(since: today) ?? 0,
              index <= marksPossible(since: config.startedAt) ?? index
        else { return [] }

        let day = label(today, calendar)
        var (counted, reached) = (0, 1)
        if let last = existing.last(where: { $0.id.contains(".\(config.sessionID).") }),
           let mark = last.id.split(separator: ".").last.flatMap({ Int($0) }) {
            let isToday = last.id.hasPrefix("\(day).")
            if mark < index {
                counted = mark
                reached = isToday ? min(index, mark + (marksPossible(since: last.date) ?? 1)) : mark + 1
            } else if isToday {
                return [] // The same callback again.
            }
        }

        let known = Set(existing.map(\.id))
        var remaining = config.rules.maxHealth - existing.reduce(0) { $0 + $1.damage }
        var hits: [Hit] = []
        while counted < reached, remaining > 0 {
            counted += 1
            let id = "\(day).\(config.sessionID).\(counted)"
            guard !known.contains(id) else { continue }
            hits.append(Hit(id: id, date: now, damage: config.rules.damagePerHit))
            remaining -= config.rules.damagePerHit
        }
        return hits
    }

    /// Whether iOS reported a mark that nobody can have reached yet. It won't report that mark
    /// again today, so real minutes would go uncounted unless monitoring starts over.
    public static func isFalseMark(
        _ index: Int, at now: Date, config: MonitorConfig,
        existing: [Hit], calendar: Calendar = .current
    ) -> Bool {
        guard index >= 1, existing.reduce(0, { $0 + $1.damage }) < config.rules.maxHealth else { return false }
        let session = "\(label(calendar.startOfDay(for: now), calendar)).\(config.sessionID)."
        let isRepeat = existing.contains { hit in
            hit.id.hasPrefix(session) && Int(hit.id.dropFirst(session.count)).map { $0 >= index } == true
        }
        return !isRepeat && newHits(reaching: index, at: now, config: config, existing: existing, calendar: calendar).isEmpty
    }

    private static func label(_ day: Date, _ calendar: Calendar) -> String {
        let parts = calendar.dateComponents([.year, .month, .day], from: day)
        return "\(parts.year!)-\(parts.month!)-\(parts.day!)"
    }
}
