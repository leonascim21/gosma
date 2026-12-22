import Foundation

/// The attacks to act out when the player comes back to the app.
public enum BattleReplay {
    public struct Step: Hashable, Identifiable, Sendable {
        public let id: String
        public let victim: Side
        /// Health actually lost, which on a knockout can be less than the hits add up to.
        public let damage: Int
        public let healthBefore: Int
        public let healthAfter: Int
        public let hitIDs: [String]
        public var isKnockout: Bool { healthAfter == 0 }
    }

    /// Beyond this many unseen hits, each slime takes all of its own in one big attack,
    /// so coming back after days away doesn't mean sitting through a dozen jumps.
    public static let individualLimit = 4

    /// The story stops where the duel did: hits taken after a slime fell or gave up are left out.
    public static func steps(for duel: Duel, seen: Set<String>) -> [Step] {
        let end = Side.allCases.compactMap { duel[$0]?.knockoutDate(under: duel.rules) }.min() ?? .distantFuture
        var pending: [(side: Side, hit: Hit)] = []
        var health: [Side: Int] = [:]
        for side in Side.allCases {
            guard let fighter = duel[side] else { continue }
            let alreadySeen = fighter.hits.filter { seen.contains($0.id) }.reduce(0) { $0 + $1.damage }
            health[side] = max(0, duel.rules.maxHealth - alreadySeen)
            pending += fighter.hits.filter { !seen.contains($0.id) && $0.date <= end }.map { (side, $0) }
        }
        pending.sort { ($0.hit.date, $0.hit.id, $0.side.rawValue) < ($1.hit.date, $1.hit.id, $1.side.rawValue) }

        var attacks = pending.map { (victim: $0.side, hits: [$0.hit]) }
        if pending.count > individualLimit, let last = pending.last?.side {
            // Whoever was hit last goes last, which keeps a knockout at the end.
            attacks = [last.opponent, last].map { side in (side, pending.filter { $0.side == side }.map(\.hit)) }
        }
        return attacks.compactMap { victim, hits in
            let before = health[victim, default: 0]
            var after = before
            var landed: [String] = []
            for hit in hits where after > 0 {
                after = max(0, after - hit.damage)
                landed.append(hit.id)
            }
            health[victim] = after
            guard let id = landed.first else { return nil }
            return Step(id: id, victim: victim, damage: before - after, healthBefore: before, healthAfter: after, hitIDs: landed)
        }
    }
}
