import DuelCore
import Foundation

/// The current duel as seen from this phone.
struct Match: Codable, Hashable {
    var duel: Duel
    let side: Side
    var isPractice = false
    /// Hits already acted out in the arena.
    var seenHitIDs: Set<String> = []
    /// My fighter as the service last accepted it. Any difference still has to be sent.
    var published: Fighter?

    var rules: DuelRules { duel.rules }
    var me: Fighter { duel[side]! }
    var rival: Fighter? { duel[side.opponent] }
    var hasUnsentChanges: Bool { !isPractice && me != published }

    mutating func updateMe(_ change: (inout Fighter) -> Void) {
        var fighter = me
        change(&fighter)
        duel[side] = fighter
    }

    /// Takes the server's version without ever losing a hit this phone already knows about.
    mutating func adopt(_ remote: Duel) {
        var merged = remote
        for owner in Side.allCases {
            guard let local = duel[owner] else { continue }
            var fighter = owner == side ? local : remote[owner] ?? local
            fighter.merge(remote[owner]?.hits ?? [])
            fighter.merge(local.hits)
            merged[owner] = fighter
        }
        duel = merged
    }
}

// MARK: - What the arena shows

extension Match {
    /// Health counting only the hits the player has already watched.
    func visibleHealth(of side: Side) -> Int {
        max(0, rules.maxHealth - visibleHits(of: side).reduce(0) { $0 + $1.damage })
    }

    func visibleHits(of side: Side) -> [Hit] {
        duel[side]?.hits.filter { seenHitIDs.contains($0.id) } ?? []
    }

    /// Attacks still to be acted out. The story ends at the first knockout.
    var pendingSteps: [BattleReplay.Step] {
        guard Side.allCases.allSatisfy({ visibleHealth(of: $0) > 0 }) else { return [] }
        let steps = BattleReplay.steps(for: duel, seen: seenHitIDs)
        guard let knockout = steps.firstIndex(where: \.isKnockout) else { return steps }
        return Array(steps[...knockout])
    }

    /// Nil while there is still something to fight for, or to watch.
    var result: MatchResult? {
        guard case .finished(let winner) = duel.phase, pendingSteps.isEmpty else { return nil }
        return switch winner {
        case nil: .draw
        case side: .won
        default: .lost
        }
    }

    func minutesSpent(by side: Side) -> Int {
        (duel[side]?.hits.count ?? 0) * rules.minutesPerHit
    }

    var endedAt: Date? {
        Side.allCases.compactMap { duel[$0]?.knockoutDate(under: rules) }.min()
    }
}

enum MatchResult { case won, lost, draw }
