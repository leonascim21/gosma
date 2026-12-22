import Foundation
import Testing
@testable import DuelCore

private let start = Date(timeIntervalSince1970: 1_800_000_000)

private func randomDuel(using random: inout SeededRandom, canForfeit: Bool = true) -> Duel {
    let rules = DuelRules(
        maxHealth: DuelRules.healthChoices.randomElement(using: &random)!,
        damagePerHit: [10, 20, 25, 30, 50].randomElement(using: &random)!
    )
    func fighter(_ name: String) -> Fighter {
        var hits = (0..<Int.random(in: 0...rules.hitsToKnockout, using: &random)).map {
            // Few distinct minutes, so ties happen.
            Hit(id: "\(name)\($0)", date: start + Double(Int.random(in: 1...60, using: &random)) * 60, damage: rules.damagePerHit)
        }
        hits.shuffle(using: &random)
        let quits = canForfeit && Int.random(in: 0..<4, using: &random) == 0
        return Fighter(
            name: name, look: .init(), hits: hits,
            forfeitedAt: quits ? start + Double(Int.random(in: 1...60, using: &random)) * 60 : nil
        )
    }
    return Duel(id: "D", rules: rules, createdAt: start, host: fighter("h"), guest: fighter("g"))
}

@Suite struct ReplayPropertyTests {
    /// What the app does: act out the first step, mark it seen, ask again. Meanwhile hits keep
    /// arriving, in any order.
    @Test(arguments: 0..<300)
    func `an interrupted replay stays continuous and ends where the duel did`(seed: Int) {
        var random = SeededRandom(seed)
        let whole = randomDuel(using: &random)
        var known = whole
        known.host.hits = []
        known.guest?.hits = []
        var late = Side.allCases.flatMap { side in whole[side]!.hits.map { (side, $0) } }.shuffled(using: &random)
        var seen: Set<String> = []
        var shown: [Side: Int] = [.host: whole.rules.maxHealth, .guest: whole.rules.maxHealth]

        while true {
            for _ in 0..<min(late.count, Int.random(in: 0...6, using: &random)) {
                let (side, hit) = late.removeLast()
                known[side]?.merge([hit])
            }
            let steps = BattleReplay.steps(for: known, seen: seen)
            if steps.isEmpty && late.isEmpty { break }
            guard let step = steps.first else { continue }
            #expect(step.healthBefore == shown[step.victim])
            #expect(step.healthAfter == max(0, step.healthBefore - step.hitIDs.count * whole.rules.damagePerHit))
            #expect(step.damage == step.healthBefore - step.healthAfter)
            #expect(seen.isDisjoint(with: step.hitIDs))
            // Sometimes the app is closed in the middle of the attack, so it starts over.
            if Int.random(in: 0..<4, using: &random) == 0 { continue }
            shown[step.victim] = step.healthAfter
            seen.formUnion(step.hitIDs)
        }
    }

    @Test(arguments: 0..<300)
    func `coming back after days away shows the winner standing, in a few attacks`(seed: Int) {
        var random = SeededRandom(seed)
        let duel = randomDuel(using: &random)
        let steps = BattleReplay.steps(for: duel, seen: [])
        #expect(steps.count <= BattleReplay.individualLimit)
        guard case .finished(let winner) = duel.phase else {
            #expect(steps.allSatisfy { !$0.isKnockout })
            return
        }
        if let winner { #expect(!steps.contains { $0.victim == winner && $0.isKnockout }) }
        if duel.host.forfeitedAt == nil, duel.guest?.forfeitedAt == nil { #expect(steps.contains { $0.isKnockout }) }
    }

    @Test func `hits taken after the rival gave up are not acted out`() {
        let hits = (1...4).map { Hit(id: "\($0)", date: start + Double($0) * 60, damage: 25) }
        let duel = Duel(
            id: "D", rules: DuelRules(maxHealth: 100, damagePerHit: 25), createdAt: start,
            host: Fighter(name: "A", look: .init(), hits: hits),
            guest: Fighter(name: "B", look: .init(), forfeitedAt: start + 90)
        )
        #expect(duel.phase == .finished(winner: .host))
        #expect(BattleReplay.steps(for: duel, seen: []).map(\.id) == ["1"])
    }
}

@Suite struct PhasePropertyTests {
    /// The two phones hear about hits in different orders and more than once.
    @Test(arguments: 0..<300)
    func `both phones agree once they know the same hits`(seed: Int) {
        var random = SeededRandom(seed)
        let whole = randomDuel(using: &random)
        var phones = [whole, whole]
        for phone in phones.indices {
            for side in Side.allCases {
                phones[phone][side]?.hits = []
                var news = whole[side]!.hits.shuffled(using: &random)
                while !news.isEmpty {
                    let count = Int.random(in: 1...news.count, using: &random)
                    phones[phone][side]?.merge(Array(news.prefix(count)) + news.prefix(1))
                    news.removeFirst(Int.random(in: 0...count, using: &random))
                }
            }
        }
        #expect(phones[0].phase == phones[1].phase && phones[0].phase == whole.phase)
        for side in Side.allCases {
            let fighter = whole[side]!
            #expect(phones[0][side]?.health(under: whole.rules) == fighter.health(under: whole.rules))
            #expect((fighter.health(under: whole.rules) == 0) == (fighter.knockoutDate(under: whole.rules) != nil))
        }
        if case .finished(let winner?) = whole.phase, let end = whole[winner.opponent]?.knockoutDate(under: whole.rules) {
            #expect(whole[winner]!.knockoutDate(under: whole.rules) ?? .distantFuture > end)
        }
    }

    /// A hit that arrives late can only change the result if it happened before the duel ended.
    @Test(arguments: 0..<300)
    func `hits taken after the end never change the winner`(seed: Int) {
        var random = SeededRandom(seed)
        var duel = randomDuel(using: &random)
        guard case .finished = duel.phase else { return }
        let before = duel.phase
        for side in Side.allCases {
            duel[side]?.merge((0..<20).map { Hit(id: "late\(side)\($0)", date: start + 7200 + Double($0), damage: 50) })
        }
        #expect(duel.phase == before)
    }
}
