import Foundation
import Testing
@testable import DuelCore

/// Fixed seeds, so a failure always reproduces (SplitMix64).
struct SeededRandom: RandomNumberGenerator {
    var state: UInt64
    init(_ seed: Int) { state = UInt64(seed) &* 0x9E37_79B9_7F4A_7C15 }
    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }
}

/// A stand-in for iOS: counts minutes in the apps from local midnight or from the start of
/// monitoring, and calls back once per mark.
private struct Phone {
    let config: MonitorConfig
    var calendar: Calendar
    var hits: [Hit] = []
    var used = 0
    var day: Date
    /// Marks iOS will not call again until its count starts over.
    var fired: Set<Int> = []
    /// Marks truly reached, on every day so far.
    var earned = 0

    init(config: MonitorConfig, calendar: Calendar) {
        self.config = config
        self.calendar = calendar
        day = calendar.startOfDay(for: config.startedAt)
    }

    /// Lives through the minute that ends at `now` and returns the mark reached, if any.
    mutating func minute(endingAt now: Date, inApps: Bool) -> Int? {
        let today = calendar.startOfDay(for: now - 1)
        if today != day { (day, used, fired) = (today, 0, []) }
        guard inApps else { return nil }
        used += 1
        let mark = used / config.rules.minutesPerHit
        guard used % config.rules.minutesPerHit == 0, config.dailyThresholds.contains(mark) else { return nil }
        earned += 1
        return fired.insert(mark).inserted ? mark : nil
    }

    mutating func callBack(_ mark: Int, at now: Date) {
        hits += HitRecorder.newHits(reaching: mark, at: now, config: config, existing: hits, calendar: calendar)
    }
}

@Suite struct HitRecorderPropertyTests {
    /// Changes at 2:00, at midnight, by half an hour, and never. Both directions.
    static let clockChanges: [(zone: String, day: DateComponents)] = [
        ("America/New_York", .init(year: 2026, month: 3, day: 7)),
        ("America/New_York", .init(year: 2026, month: 10, day: 31)),
        ("America/Santiago", .init(year: 2026, month: 9, day: 5)),
        ("America/Santiago", .init(year: 2026, month: 4, day: 3)),
        ("America/Havana", .init(year: 2026, month: 10, day: 31)),
        ("Africa/Cairo", .init(year: 2026, month: 4, day: 23)),
        ("Australia/Lord_Howe", .init(year: 2026, month: 10, day: 3)),
        ("America/Sao_Paulo", .init(year: 2026, month: 12, day: 22)),
    ]

    private static func calendar(_ zone: String) -> Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: zone)!
        return calendar
    }

    private static func phone(_ change: Int, using random: inout SeededRandom) -> Phone {
        let (zone, day) = clockChanges[change]
        let calendar = calendar(zone)
        let start = calendar.date(from: day)! + Double(Int.random(in: 0..<(24 * 60), using: &random)) * 60
        let rules = DuelRules(
            maxHealth: DuelRules.healthChoices.randomElement(using: &random)!,
            minutesPerHit: DuelRules.minuteChoices.randomElement(using: &random)!,
            damagePerHit: [10, 20, 25, 30, 50].randomElement(using: &random)!
        )
        return Phone(config: MonitorConfig(duelID: "D", sessionID: "S", startedAt: start, rules: rules), calendar: calendar)
    }

    /// Flips between using the apps and not, in stretches of up to two hours.
    private static func usage(minutes: Int, using random: inout SeededRandom) -> [Bool] {
        var result: [Bool] = []
        while result.count < minutes {
            let inApps = Bool.random(using: &random)
            result += Array(repeating: inApps, count: Int.random(in: 1...120, using: &random))
        }
        return Array(result.prefix(minutes))
    }

    @Test(arguments: clockChanges.indices, 0..<6)
    func `prompt callbacks charge exactly what was earned`(change: Int, seed: Int) {
        var random = SeededRandom(seed * 100 + change)
        var phone = Self.phone(change, using: &random)
        for (minute, inApps) in Self.usage(minutes: 3 * 24 * 60, using: &random).enumerated() {
            let now = phone.config.startedAt + Double(minute + 1) * 60
            guard let mark = phone.minute(endingAt: now, inApps: inApps) else { continue }
            // Up to 35 s early, up to 20 s late, now and then twice. Never across midnight.
            let nextDay = phone.calendar.date(byAdding: .day, value: 1, to: phone.day)!
            let delivered = min(now + Double.random(in: -35...20, using: &random), nextDay - 1)
            phone.callBack(mark, at: delivered)
            if Int.random(in: 0..<4, using: &random) == 0 { phone.callBack(mark, at: min(delivered + 5, nextDay - 1)) }
            #expect(phone.hits.count == min(phone.earned, phone.config.rules.hitsToKnockout))
        }
        #expect(Set(phone.hits.map(\.id)).count == phone.hits.count)
    }

    @Test(arguments: clockChanges.indices, 0..<6)
    func `late, skipped and repeated callbacks never overcharge`(change: Int, seed: Int) {
        var random = SeededRandom(seed * 100 + change + 50_000)
        var phone = Self.phone(change, using: &random)
        var waiting: [(mark: Int, due: Date)] = []
        for (minute, inApps) in Self.usage(minutes: 3 * 24 * 60, using: &random).enumerated() {
            let now = phone.config.startedAt + Double(minute + 1) * 60
            if let mark = phone.minute(endingAt: now, inApps: inApps), Int.random(in: 0..<5, using: &random) > 0 {
                let delay = Bool.random(using: &random) ? 0 : Double.random(in: 0...1200, using: &random)
                waiting.append((mark, now + delay))
                if Int.random(in: 0..<4, using: &random) == 0 { waiting.append((mark, now + delay + 90)) }
            }
            for (mark, due) in waiting where due <= now { phone.callBack(mark, at: now) }
            waiting.removeAll { $0.due <= now }
            #expect(phone.hits.count <= phone.earned)
        }
    }

    /// The iOS 26 bug: every mark goes off within seconds although nobody touched the apps.
    @Test(arguments: clockChanges.indices, 0..<6)
    func `a storm of false marks costs one hit at most`(change: Int, seed: Int) {
        var random = SeededRandom(seed * 100 + change + 90_000)
        var phone = Self.phone(change, using: &random)
        let calm = Int.random(in: 0..<(2 * 24 * 60), using: &random)
        for (minute, inApps) in Self.usage(minutes: calm, using: &random).enumerated() {
            let now = phone.config.startedAt + Double(minute + 1) * 60
            if let mark = phone.minute(endingAt: now, inApps: inApps) { phone.callBack(mark, at: now) }
        }
        let before = phone.hits.count
        let storm = phone.config.startedAt + Double(calm + 1) * 60
        for mark in phone.config.dailyThresholds where !phone.fired.contains(mark) {
            phone.callBack(mark, at: storm + Double(mark) * 0.2)
        }
        #expect(phone.hits.count <= before + 1)
    }

    /// Reported with the phone charging and untouched for hours, so mostly at night.
    @Test(arguments: clockChanges.indices, 0..<6)
    func `a storm before the first use of the day costs one hit at most, in any order`(change: Int, seed: Int) {
        var random = SeededRandom(seed * 100 + change + 130_000)
        var phone = Self.phone(change, using: &random)
        let days = Int.random(in: 1...2, using: &random)
        let night = phone.calendar.date(byAdding: .day, value: days, to: phone.day)! + Double.random(in: 0...36_000, using: &random)
        let used = Self.usage(minutes: days * 24 * 60, using: &random)
        for (minute, inApps) in used.enumerated() {
            let now = phone.config.startedAt + Double(minute + 1) * 60
            guard now < night, now <= phone.calendar.startOfDay(for: night) else { break }
            if let mark = phone.minute(endingAt: now, inApps: inApps) { phone.callBack(mark, at: min(now, phone.calendar.startOfDay(for: night) - 1)) }
        }
        let before = phone.hits.count
        for (order, mark) in phone.config.dailyThresholds.shuffled(using: &random).enumerated() {
            phone.callBack(mark, at: night + Double(order) * 0.2)
        }
        #expect(phone.hits.count <= before + 1)
    }

    @Test(arguments: clockChanges.indices)
    func `a storm at midnight costs nothing`(change: Int) {
        var random = SeededRandom(change)
        var phone = Self.phone(change, using: &random)
        let midnight = phone.calendar.date(byAdding: .day, value: 2, to: phone.day)!
        for mark in phone.config.dailyThresholds { phone.callBack(mark, at: midnight + Double(mark) * 0.2) }
        #expect(phone.hits.isEmpty)
    }

    /// Whether iOS starts its count over when the time zone changes isn't documented, so neither may overcharge.
    @Test(arguments: [true, false], 0..<40)
    func `travelling never overcharges`(countStartsOver: Bool, seed: Int) {
        var random = SeededRandom(seed)
        var phone = Self.phone(seed % Self.clockChanges.count, using: &random)
        for (minute, inApps) in Self.usage(minutes: 3 * 24 * 60, using: &random).enumerated() {
            if minute % 500 == 499 {
                phone.calendar.timeZone = TimeZone(secondsFromGMT: Int.random(in: -11...13, using: &random) * 3600)!
                let today = phone.calendar.startOfDay(for: phone.config.startedAt + Double(minute) * 60)
                if !countStartsOver { phone.day = today }
            }
            let now = phone.config.startedAt + Double(minute + 1) * 60
            if let mark = phone.minute(endingAt: now, inApps: inApps) { phone.callBack(mark, at: now) }
            #expect(phone.hits.count <= phone.earned)
        }
    }
}
