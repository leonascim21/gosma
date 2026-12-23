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

    @Test func `only a finished duel is over`() {
        #expect(!duel(guest: nil).isOver && !duel(host: [hit("1", 1)]).isOver)
        #expect(duel(host: [hit("1", 1), hit("2", 2)]).isOver)
    }

    @Test func `a fighter saved before there were rematches still loads`() throws {
        let fighter = duel(host: [hit("1", 1)]).host
        let saved = try JSONEncoder().encode(fighter)
        #expect(!String(decoding: saved, as: UTF8.self).contains("rematch"))
        #expect(try JSONDecoder().decode(Fighter.self, from: saved) == fighter)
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

@Suite struct RivalNewsTests {
    @Test func `the rival accepting is news for the host`() {
        #expect(RivalNews(for: .host, from: duel(guest: nil), to: duel()) == .accepted)
        // One notification at most, and this is the one that explains the rest.
        #expect(RivalNews(for: .host, from: duel(guest: nil), to: duel(guest: [hit("1", 1)])) == .accepted)
        #expect(RivalNews(for: .host, from: duel(guest: nil), to: duel(guest: nil)) == nil)
    }

    @Test func `only the rival's new hits are news`() {
        let hurtHost = duel(host: [hit("1", 1)])
        #expect(RivalNews(for: .guest, from: duel(), to: hurtHost) == .gotHit)
        #expect(RivalNews(for: .host, from: duel(), to: hurtHost) == nil)
        #expect(RivalNews(for: .guest, from: hurtHost, to: hurtHost) == nil)
    }

    @Test func `the end of a duel is never given away`() {
        let over = duel(guest: [hit("1", 1), hit("2", 2)])
        #expect(RivalNews(for: .host, from: duel(guest: [hit("1", 1)]), to: over) == nil)
        #expect(RivalNews(for: .host, from: duel(guest: nil), to: over) == nil)
    }

    @Test func `another duel has no news about this one`() {
        let next = Duel(id: "XYZ789", rules: DuelRules(), createdAt: start, host: duel().host, guest: duel().guest)
        #expect(RivalNews(for: .host, from: duel(guest: nil), to: next) == nil)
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

@Suite struct InviteCodeTests {
    @Test func `codes round trip through links`() {
        let code = InviteCode.random()
        #expect(InviteCode.link(for: code).absoluteString == "gosma://duel/\(code)")
        #expect(InviteCode.code(from: InviteCode.link(for: code)) == code)
    }
    @Test func `typed codes are cleaned up`() {
        #expect(InviteCode.normalize(" abc2-3456 ") == "ABC23456")
        #expect(InviteCode.normalize("ABCD210O") == nil)
        #expect(InviteCode.normalize("\u{212A}BC23456") == nil) // The Kelvin sign, which equals a K.
        #expect(InviteCode.code(from: URL(string: "https://duel/ABC23456")!) == nil)
    }
}
