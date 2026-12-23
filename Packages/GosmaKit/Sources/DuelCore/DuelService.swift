import Foundation

/// Where duels live. Each player only ever writes their own fighter.
public protocol DuelService: Sendable {
    /// Publishes a new duel and returns it with its invite code as `id`.
    func create(rules: DuelRules, host: Fighter) async throws(DuelServiceError) -> Duel
    func fetch(code: String) async throws(DuelServiceError) -> Duel
    /// Claims the guest seat. Exactly one player can ever claim it.
    func join(code: String, as guest: Fighter) async throws(DuelServiceError) -> Duel
    func publish(_ fighter: Fighter, side: Side, code: String) async throws(DuelServiceError)
    /// Takes back an invite nobody accepted.
    func cancel(code: String) async throws(DuelServiceError)
}

public enum DuelServiceError: Error, Hashable, Sendable {
    case notSignedIn
    case notFound
    case alreadyTaken
    case cannotJoinOwnDuel
    case alreadyOver
    case offline
    case unknown(String)
}
