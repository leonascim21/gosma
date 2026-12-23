import Foundation
import Testing
@testable import DuelCore

private let start = Date(timeIntervalSince1970: 1_800_000_000)
private func hit(_ id: String, _ minutes: Double, _ damage: Int = 50) -> Hit {
    Hit(id: id, date: start + minutes * 60, damage: damage)
}
private func duel(host: [Hit] = [], guest: [Hit]? = []) -> Duel {
    Duel(
        id: "ABC234", rules: DuelRules(maxHealth: 100, minutesPerHit: 10, damagePerHit: 50), createdAt: start,
        host: Fighter(name: "A", look: .init(), hits: host),
        guest: guest.map { Fighter(name: "B", look: .init(), hits: $0) }
    )
}

@Suite struct DuelTests {
    @Test func `phases follow health`() {
        #expect(duel(guest: nil).phase == .waitingForRival)
        #expect(duel(host: [hit("1", 1)]).phase == .active)
        #expect(duel(host: [hit("1", 1), hit("2", 2)]).phase == .finished(winner: .guest))
    }

    @Test func `when both fell the later one wins`() {
        let both = duel(host: [hit("1", 1), hit("2", 9)], guest: [hit("3", 1), hit("4", 5)])
        #expect(both.phase == .finished(winner: .host))
        let tie = duel(host: [hit("1", 1), hit("2", 5)], guest: [hit("3", 1), hit("4", 5)])
        #expect(tie.phase == .finished(winner: nil))
    }

    @Test func `forfeit ends the duel`() {
        var d = duel()
        d.host.forfeitedAt = start
        #expect(d.host.health(under: d.rules) == 0)
        #expect(d.phase == .finished(winner: .guest))
    }

    @Test func `merging is idempotent`() {
        var fighter = duel().host
        fighter.merge([hit("1", 1)])
        fighter.merge([hit("1", 1), hit("2", 2)])
        fighter.merge([hit("3", 3), hit("3", 3)])
        #expect(fighter.hits.map(\.id) == ["1", "2", "3"])
    }

    @Test(arguments: [(100, 10, 10), (100, 30, 4), (50, 50, 1), (50, 200, 1)])
    func `hits to knockout rounds up`(health: Int, damage: Int, expected: Int) {
        #expect(DuelRules(maxHealth: health, damagePerHit: damage).hitsToKnockout == expected)
    }

    @Test func `unknown accessories fall back`() throws {
        let json = Data(#"{"color":"plaid","hat":"crown","eyewear":"laser"}"#.utf8)
        #expect(try JSONDecoder().decode(SlimeLook.self, from: json) == SlimeLook(color: .grape, hat: .crown))
    }
}

@Suite struct ReplayTests {
    @Test func `only unseen hits play, in order`() {
        let d = duel(host: [hit("a", 1), hit("c", 3)], guest: [hit("b", 2)])
        let steps = BattleReplay.steps(for: d, seen: ["a"])
        #expect(steps.map(\.id) == ["b", "c"])
        #expect(steps.map(\.healthAfter) == [50, 0])
        #expect(steps.last?.isKnockout == true)
    }

    @Test func `long absences are condensed`() {
        var d = duel(host: (1...6).map { hit("h\($0)", Double($0), 10) }, guest: [hit("z", 7, 10)])
        d.rules.damagePerHit = 10
        let steps = BattleReplay.steps(for: d, seen: [])
        #expect(steps.count == 2)
        #expect(steps[0].damage == 60 && steps[0].healthAfter == 40 && steps[0].hitIDs.count == 6)
    }
}

@Suite struct HitRecorderTests {
    let calendar: Calendar = {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "America/Sao_Paulo")!
        return c
    }()
    var noon: Date { calendar.date(from: DateComponents(year: 2026, month: 12, day: 22, hour: 12))! }
    var config: MonitorConfig {
        MonitorConfig(duelID: "X", sessionID: "S", startedAt: noon, rules: DuelRules(maxHealth: 100, minutesPerHit: 10, damagePerHit: 25))
    }
    func record(_ index: Int, minutes: Double, existing: [Hit] = []) -> [Hit] {
        HitRecorder.newHits(reaching: index, at: noon + minutes * 60, config: config, existing: existing, calendar: calendar)
    }

    private func isFalse(_ index: Int, minutes: Double, existing: [Hit] = []) -> Bool {
        HitRecorder.isFalseMark(index, at: noon + minutes * 60, config: config, existing: existing, calendar: calendar)
    }

    @Test func `only marks nobody can have reached are false`() {
        #expect(isFalse(1, minutes: 0.1)) // Seconds after the start.
        #expect(!isFalse(1, minutes: 10))
        let first = record(1, minutes: 10)
        #expect(!isFalse(1, minutes: 11, existing: first)) // The same callback again.
        #expect(isFalse(2, minutes: 10.1, existing: first)) // The rest of a burst.
        #expect(!isFalse(2, minutes: 20, existing: first))
        let fallen = (1...4).map { Hit(id: "old.\($0)", date: noon, damage: 25) }
        #expect(!isFalse(1, minutes: 0.1, existing: fallen))
    }

    @Test func `counting works again after a false burst, without looping`() throws {
        let fresh = try #require(config.recovered(at: noon + 5))
        #expect(fresh.sessionID != config.sessionID && fresh.duelID == config.duelID && fresh.rules == config.rules)
        let hits = HitRecorder.newHits(reaching: 1, at: noon + 11 * 60, config: fresh, existing: [], calendar: calendar)
        #expect(hits.count == 1)
        #expect(fresh.recovered(at: noon + 8) == nil)
        #expect(fresh.recovered(at: noon + 11 * 60) != nil)
    }

    @Test func `a mark becomes one hit, once`() {
        let first = record(1, minutes: 10)
        #expect(first.map(\.id) == ["2026-12-22.S.1"])
        #expect(record(1, minutes: 11, existing: first).isEmpty)
    }
    @Test func `impossible marks are dropped`() { #expect(record(3, minutes: 5).isEmpty) }
    @Test func `skipped marks are recovered`() {
        let first = record(1, minutes: 10)
        #expect(record(3, minutes: 40, existing: first).map(\.id) == ["2026-12-22.S.2", "2026-12-22.S.3"])
    }
    @Test func `the first callback of a count costs one hit`() { #expect(record(3, minutes: 40).count == 1) }
    @Test func `hits stop at the knockout`() {
        let first = record(1, minutes: 10)
        #expect(record(9, minutes: 200, existing: first).count == 3)
    }
    @Test func `the next day counts again`() {
        let first = record(1, minutes: 10)
        #expect(record(1, minutes: 24 * 60, existing: first).map(\.id) == ["2026-12-23.S.1"])
    }
    /// iOS 26 can fire every mark the instant a day starts. Next to that, losing the odd hit whose
    /// callback straddles midnight is nothing.
    @Test func `marks right after midnight are dropped`() {
        #expect((1...4).flatMap { record($0, minutes: 12 * 60 + 0.1) }.isEmpty)
    }
    @Test func `marks that come too fast wait their turn`() {
        var hits = record(1, minutes: 60)
        for mark in 2...4 { hits += record(mark, minutes: 60.1, existing: hits) }
        #expect(hits.count == 1)
        // Ten more real minutes prove one more mark, not three.
        #expect(record(4, minutes: 70, existing: hits).map(\.id) == ["2026-12-22.S.2"])
    }
    @Test func `turning the clock back does not stop the damage`() {
        let first = record(1, minutes: 10)
        #expect(record(2, minutes: -48 * 60, existing: first).count == 1)
    }
    @Test func `a count that goes on in another time zone is not charged twice`() {
        let first = record(1, minutes: 10)
        let hits = first + record(3, minutes: 60, existing: first)
        var tokyo = calendar
        tokyo.timeZone = TimeZone(identifier: "Asia/Tokyo")!
        let landed = HitRecorder.newHits(reaching: 4, at: noon + 12 * 3600, config: config, existing: hits, calendar: tokyo)
        #expect(landed.map(\.id) == ["2026-12-23.S.4"])
    }
    @Test func `thresholds fit in a day`() {
        #expect(config.dailyThresholds == [1, 2, 3, 4])
        let long = MonitorConfig(duelID: "X", startedAt: noon, rules: DuelRules(maxHealth: 200, minutesPerHit: 60, damagePerHit: 1))
        #expect(long.dailyThresholds.count == 23)
    }
}

@Suite struct InviteCodeTests {
    @Test func `codes round trip through links`() {
        let code = InviteCode.random()
        #expect(InviteCode.link(for: code).absoluteString == "gosma://duel/\(code)")
        #expect(InviteCode.code(from: InviteCode.link(for: code)) == code)
    }
    @Test func `typed codes are cleaned up`() {
        #expect(InviteCode.normalize(" abc2-3456 ") == "ABC23456")
        #expect(InviteCode.normalize("ABCD210O") == nil)
        #expect(InviteCode.code(from: URL(string: "https://duel/ABC23456")!) == nil)
    }
}
