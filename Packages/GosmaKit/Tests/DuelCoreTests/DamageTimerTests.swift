import Foundation
import Testing
@testable import DuelCore

private let calendar: Calendar = {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(identifier: "America/Sao_Paulo")!
    return calendar
}()
private let noon = calendar.date(from: DateComponents(year: 2026, month: 12, day: 22, hour: 12))!
private func at(_ minutes: Double) -> Date { noon + minutes * 60 }

@Suite final class DamageTimerTests {
    var timer = DamageTimer(duelID: "D", rules: DuelRules(minutesPerHit: 15, damagePerHit: 10, cooldownMinutes: 30))

    /// Uses the apps for these marks, one a minute, in a pass opened at `start`.
    @discardableResult
    private func use(_ marks: ClosedRange<Int>, from start: Double) -> [DamageTimer.Reaction] {
        marks.map { reach($0, at: start + Double($0)) }
    }
    private func reach(_ mark: Int, at minutes: Double) -> DamageTimer.Reaction {
        timer.reach(mark, passID: timer.pass?.id ?? "-", at: at(minutes), calendar: calendar)
    }
    // `#expect` can't call what changes a value, so these go through the class.
    private func open(at minutes: Double) -> DamageTimer.Pass { timer.openPass(at: at(minutes)) }
    private func check(at minutes: Double) -> DamageTimer.Check { timer.check(at: at(minutes)) }
    private func stepIn(at minutes: Double) -> Bool { timer.stepIn(at: at(minutes)) }
    private func restart(at minutes: Double) -> DamageTimer.Pass? { timer.restartPass(at: at(minutes)) }
    private func reach(_ mark: Int, of passID: String?, at minutes: Double) -> DamageTimer.Reaction {
        timer.reach(mark, passID: passID ?? "-", at: at(minutes), calendar: calendar)
    }
    private func isHit(_ reaction: DamageTimer.Reaction?) -> Bool {
        if case .hit = reaction { true } else { false }
    }

    @Test func `whoever comes back at the time shown finds a full timer`() {
        timer.openPass(at: at(0))
        use(1...14, from: 0)
        timer.leave(at: at(14.8))
        let shown = timer.refillsAt(from: at(15))!.roundedUpToMinute
        #expect(shown == at(45))
        #expect(shown.roundedUpToMinute == shown)
        #expect(timer.minutesLeft(at: shown) == 15)
    }

    // MARK: The countdown keeps its place

    @Test func `fourteen minutes in, leaving and coming back leaves one minute`() {
        timer.openPass(at: at(0))
        use(1...14, from: 0)
        timer.leave(at: at(14))
        #expect(timer.minutesLeft(at: at(20)) == 1)
        #expect(self.open(at: 20).minutesToHit == 1)
        #expect(isHit(reach(1, at: 21)))
    }

    @Test(arguments: [(43.9, 1), (44.0, 15), (500.0, 15)])
    func `only a whole cooldown away fills it up again`(back: Double, left: Int) {
        timer.openPass(at: at(0))
        use(1...14, from: 0)
        timer.leave(at: at(14))
        #expect(timer.minutesLeft(at: at(back)) == left)
        #expect(timer.refillsAt(from: at(20)) == at(44))
        #expect(self.open(at: back).minutesToHit == left)
    }

    @Test func `peeking in starts the cooldown over`() {
        timer.openPass(at: at(0))
        use(1...14, from: 0)
        timer.leave(at: at(14))
        timer.openPass(at: at(40))
        timer.leave(at: at(40.5))
        #expect(timer.minutesLeft(at: at(45)) == 1)
        #expect(timer.refillsAt(from: at(45)) == at(70.5))
    }

    @Test func `visits under a minute add up`() {
        timer.openPass(at: at(0))
        use(1...14, from: 0)
        timer.leave(at: at(14) + 55)
        #expect(timer.secondsLeft(at: at(16)) == 5)
        #expect(self.open(at: 16).carried == 55)
        #expect(isHit(reach(1, at: 16.1)))
        #expect(timer.secondsLeft(at: at(17)) == 900)
    }

    @Test func `turning around at the door costs nothing`() {
        timer.openPass(at: at(0))
        timer.leave(at: at(0.9), wentIn: false)
        #expect(timer.secondsLeft(at: at(1)) == 900)

        timer.openPass(at: at(1))
        use(1...14, from: 1)
        timer.leave(at: at(15))
        timer.openPass(at: at(43))
        timer.leave(at: at(43.1), wentIn: false)
        #expect(timer.refillsAt(from: at(43.1)) == at(45))
    }

    @Test func `turning around after a false mark doesn't refill the timer`() {
        timer.openPass(at: at(0))
        use(1...14, from: 0)
        timer.leave(at: at(14))
        timer.openPass(at: at(20))
        #expect(reach(1, at: 20.03) == .falseMark)
        #expect(self.restart(at: 20.03) != nil)
        timer.leave(at: at(20.1), wentIn: false)
        #expect(timer.minutesLeft(at: at(20.1)) == 1)
        #expect(timer.refillsAt(from: at(20.1)) == at(44))
    }

    @Test func `a break inside a pass isn't charged`() {
        timer.openPass(at: at(0))
        #expect(reach(1, at: 2.5) == .counted) // Out for a minute and a half of that.
        timer.leave(at: at(2.5))
        #expect(timer.secondsLeft(at: at(2.5)) == 840)
    }

    @Test func `saying so long after leaving changes nothing`() {
        timer.openPass(at: at(0))
        use(1...14, from: 0)
        timer.leave(at: at(60))
        #expect(timer.secondsLeft(at: at(60)) == 900)
    }

    @Test func `what Shortcuts saw counts, whoever notices first that the pass ended`() {
        for isChecked in [true, false] {
            timer = DamageTimer(duelID: "D", rules: timer.rules)
            timer.openPass(at: at(0))
            timer.stepOut(at: at(0) + 55)
            if isChecked { _ = self.check(at: 6) } else { _ = self.stepIn(at: 6) }
            #expect(timer.pass == nil && timer.secondsLeft(at: at(6)) == 845)
        }
    }

    @Test func `leaving through Shortcuts counts from when the app closed`() {
        timer.openPass(at: at(0))
        use(1...6, from: 0)
        timer.stepOut(at: at(6.5))
        #expect(!timer.isIn && timer.refillsAt(from: at(8)) == at(36.5))
        timer.leave(at: at(8))
        #expect(timer.refillsAt(from: at(8)) == at(36.5) && timer.secondsLeft(at: at(8)) == 510)
    }

    @Test func `a hit fills the timer and ends the pass`() {
        timer.openPass(at: at(0))
        let id = timer.pass!.id
        #expect(use(1...15, from: 0).last == .hit(Hit(id: id, date: at(15), damage: 10)))
        #expect(timer.pass == nil && timer.minutesLeft(at: at(15)) == 15 && timer.refillsAt(from: at(15)) == nil)
        #expect(reach(15, of: id, at: 15) == .ignored)
    }

    // MARK: Noticing that someone left

    @Test func `the pass ends a few minutes after the last mark`() {
        timer.openPass(at: at(0))
        #expect(timer.pass?.nextCheck == at(4))
        use(1...3, from: 0)
        #expect(self.check(at: 2) == .nothing) // iOS also calls when a check is replaced.
        #expect(self.check(at: 4) == .later(at(7)))
        #expect(self.check(at: 4) == .nothing)
        #expect(self.check(at: 7) == .expired)
        #expect(timer.pass == nil && timer.minutesLeft(at: at(8)) == 12)
        #expect(timer.refillsAt(from: at(8)) == at(33))
    }

    @Test func `away for a cooldown without anyone noticing still counts as away`() {
        timer.openPass(at: at(0))
        use(1...10, from: 0)
        #expect(reach(11, at: 60) == .expired)
        #expect(timer.pass == nil && timer.minutesLeft(at: at(60)) == 14)
    }

    // MARK: Shortcuts

    @Test func `an app opened without a pass needs a yes, and with one it doesn't`() {
        #expect(self.stepIn(at: 0))
        timer.openPass(at: at(0))
        #expect(!self.stepIn(at: 0.1))
        #expect(!self.stepIn(at: 3))
        #expect(self.stepIn(at: 4.1)) // Long gone, even if iOS never woke us up to notice.
    }

    @Test func `closing the app means being asked again, unless it was a glance`() {
        timer.openPass(at: at(0))
        use(1...14, from: 0)
        timer.stepOut(at: at(14))
        #expect(!self.stepIn(at: 14.4))
        timer.stepOut(at: at(14.5))
        #expect(self.stepIn(at: 16))
        #expect(timer.pass == nil && timer.minutesLeft(at: at(16)) == 1)
        #expect(timer.refillsAt(from: at(16)) == at(44.5))
    }

    @Test func `minutes that keep coming prove the app wasn't really closed`() {
        timer.openPass(at: at(0))
        use(1...3, from: 0)
        timer.stepOut(at: at(3.5)) // Control Center.
        #expect(reach(4, at: 4) == .counted && timer.pass?.steppedOutAt != nil) // Could be a late callback.
        #expect(reach(5, at: 5) == .counted && timer.pass?.steppedOutAt == nil)
        #expect(!self.stepIn(at: 9))
    }

    // MARK: iOS misbehaving

    @Test func `marks nobody can have reached cost nothing`() {
        timer.openPass(at: at(0))
        #expect((1...15).allSatisfy { reach($0, at: 0.03) == .falseMark })
        #expect(timer.minutesLeft(at: at(0.1)) == 15)
        use(1...3, from: 0)
        #expect(reach(15, at: 4) == .falseMark)
    }

    @Test(arguments: [(5, 2), (15, 5)])
    func `a burst in the middle of a pass is no hit`(minutesPerHit: Int, used: Int) {
        timer = DamageTimer(duelID: "D", rules: DuelRules(minutesPerHit: minutesPerHit))
        timer.openPass(at: at(0))
        // One minute in every three on the long timer, so the clock leaves room for false ones.
        for mark in 1...used { _ = reach(mark, at: minutesPerHit == 5 ? Double(mark) : Double(mark) * 3) }
        let burst = (used + 1...minutesPerHit).map { reach($0, at: Double(minutesPerHit) + 0.02) }
        #expect(burst.contains(.falseMark) && !burst.contains(where: isHit))
    }

    @Test func `after a false mark the visit is counted afresh, but not forever`() throws {
        timer.openPass(at: at(0))
        use(1...3, from: 0)
        let old = timer.pass!.id
        #expect(reach(15, at: 3.1) == .falseMark)
        let fresh = try #require(self.restart(at: 3.1))
        #expect(fresh.id != old && fresh.minutesToHit == 12)
        #expect(reach(4, of: old, at: 4) == .ignored)
        #expect(use(1...12, from: 3.1).filter(isHit).count == 1)

        timer.openPass(at: at(100))
        #expect(self.restart(at: 100) != nil && self.restart(at: 100) != nil)
        #expect(self.restart(at: 100) == nil)
    }

    @Test func `missed and late callbacks are made up for`() {
        timer.openPass(at: at(0))
        #expect(reach(1, at: 1) == .counted)
        #expect(reach(2, at: 2.9) == .counted)
        #expect(reach(3, at: 3) == .counted)
        #expect(reach(7, at: 7) == .counted)
        #expect(reach(5, at: 7) == .ignored)
        #expect(timer.minutesLeft(at: at(7)) == 8)
    }

    @Test func `midnight starts iOS over, not the timer`() {
        let late = 11.0 * 60 + 50
        timer.openPass(at: at(late))
        use(1...9, from: late)
        #expect(reach(1, at: 12 * 60 + 1) == .counted)
        #expect(timer.minutesLeft(at: at(12 * 60 + 1)) == 5)
        let rest = (2...6).map { reach($0, at: 12 * 60 + Double($0)) }
        #expect(rest.map(isHit) == [false, false, false, false, true])
    }

    @Test func `turning the clock back neither stops the damage nor fills the timer`() {
        timer.openPass(at: at(0))
        use(1...3, from: 0)
        #expect(reach(4, at: -600) == .counted)
        #expect(reach(5, at: -599) == .counted)
        timer.leave(at: at(-599))
        #expect(timer.minutesLeft(at: at(-590)) == 10)
        #expect(timer.minutesLeft(at: at(-700)) == 10)
        #expect(timer.refillsAt(from: at(-700)) == at(-670))
    }

    @Test func `rules saved before cooldowns existed still load`() throws {
        let old = Data(#"{"maxHealth":100,"minutesPerHit":15,"damagePerHit":10}"#.utf8)
        #expect(try JSONDecoder().decode(DuelRules.self, from: old).cooldownMinutes == 30)
    }
}

/// Whole days of someone wandering in and out of their apps, on a phone that skips, delays and invents callbacks.
@Suite struct DamageTimerPropertyTests {
    struct Trouble { var skips = 0.0, storms = 0.0, deafness = 0.0 }

    /// Returns the hits taken, the minutes really used, and the timer.
    private func live(seed: Int, trouble: Trouble) -> (hits: [Hit], used: Int, longestFree: Int) {
        var random = SeededRandom(seed)
        func chance(_ p: Double) -> Bool { Double.random(in: 0..<1, using: &random) < p }
        let rules = DuelRules(maxHealth: 200, minutesPerHit: [5, 10, 15, 30, 60].randomElement(using: &random)!, cooldownMinutes: [15, 30, 60].randomElement(using: &random)!)
        var timer = DamageTimer(duelID: "D", rules: rules)
        var hits: [Hit] = [], used = 0, count = 0, isIn = false, passID: String?
        var sinceHit = 0, longestFree = 0, away = 0
        for minute in 1...(2 * 24 * 60) {
            let now = at(Double(minute))
            if chance(isIn ? 0.1 : 0.05) { isIn.toggle() }
            // Blocked again since: ask to be let in.
            if isIn, timer.pass == nil { timer.openPass(at: now - 60) }
            if timer.pass?.id != passID { (passID, count) = (timer.pass?.id, 0) }
            if calendar.component(.hour, from: now) == 0, calendar.component(.minute, from: now) == 0 { count = 0 }
            if isIn, let pass = timer.pass {
                away = 0; used += 1; count += 1; sinceHit += 1
                var marks = [count]
                if chance(trouble.storms) { marks = Array(count...max(count, pass.minutesToHit)) }
                if chance(trouble.skips) { marks.removeFirst() }
                for mark in marks {
                    switch timer.reach(mark, passID: pass.id, at: now, calendar: calendar) {
                    case .hit(let hit): hits.append(hit); sinceHit = 0
                    case .falseMark: _ = timer.restartPass(at: now)
                    case .ignored, .counted, .expired: break
                    }
                }
                longestFree = max(longestFree, sinceHit)
            } else {
                away += 1
                if away >= rules.cooldownMinutes { sinceHit = 0 }
            }
            if let check = timer.pass?.nextCheck, now >= check, !chance(trouble.deafness) { _ = timer.check(at: now) }
        }
        #expect(Set(hits.map(\.id)).count == hits.count)
        #expect(hits.count * rules.minutesPerHit <= used + hits.count, "charged for more than was used, seed \(seed)")
        return (hits, used, longestFree - rules.minutesPerHit)
    }

    @Test(arguments: 0..<60) func `on a phone that behaves, nobody gets away with more than a timer`(seed: Int) {
        let life = live(seed: seed, trouble: Trouble())
        #expect(life.longestFree <= 1)
    }

    @Test(arguments: 0..<60) func `on a phone that doesn't, nobody is charged for minutes they didn't use`(seed: Int) {
        _ = live(seed: seed, trouble: Trouble(skips: 0.2, storms: 0.05, deafness: 0.5))
    }
}
