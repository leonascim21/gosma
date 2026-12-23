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
    /// The duel this one is a rematch of, for whoever created the invite.
    var rematchOf: LastDuel?

    /// A finished duel, where both players look for each other's invite to a rematch.
    struct LastDuel: Codable, Hashable {
        let code: String
        /// Mine in that duel.
        let side: Side
        let rivalName: String
    }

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
        // Agreed on when the duel started; the host's phone could still rewrite them.
        merged.rules = duel.rules
        merged.createdAt = duel.createdAt
        for owner in Side.allCases {
            guard let local = duel[owner] else { continue }
            var fighter = owner == side ? local : remote[owner] ?? local
            fighter.hits = local.hits
            fighter.merge(remote[owner]?.hits ?? [])
            fighter.forfeitedAt = [local.forfeitedAt, fighter.forfeitedAt].compactMap(\.self).min()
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

    /// Whoever falls first loses, so a loss can still turn into a win: the rival's phone may hold an
    /// earlier knockout it hasn't sent. It stops counting once it knows the duel is over.
    var couldStillWin: Bool {
        guard result == .lost, !isPractice, me.forfeitedAt == nil, let rival else { return false }
        return rival.knockoutDate(under: rules) == nil && rival.isTracking
    }

    func minutesSpent(by side: Side) -> Int {
        (duel[side]?.hits.count ?? 0) * rules.minutesPerHit
    }
}

enum MatchResult { case won, lost, draw }
