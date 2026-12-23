/// What the rival did while the app was closed, when it's worth a notification.
public enum RivalNews: Hashable, Sendable {
    case accepted
    case gotHit

    /// The one thing worth telling between two looks at the same duel, for the player on `side`.
    /// Nil once the duel is over: a notification must not give the ending away.
    public init?(for side: Side, from before: Duel, to after: Duel) {
        guard before.id == after.id, !after.isOver, let rival = after[side.opponent] else { return nil }
        if let known = before[side.opponent] {
            guard rival.hits.count > known.hits.count else { return nil }
            self = .gotHit
        } else {
            self = .accepted
        }
    }
}
