import CloudKit
import DuelCore

/// Duels in CloudKit's public database: no server and no login of our own.
///
/// By default everyone can read a public record but only its creator can change it, so each player
/// gets a record of their own:
/// - `duel-CODE`: the rules. Created by the host, last, so a duel never shows up half made.
/// - `CODE-host` and `CODE-guest`: one fighter each. Creating `CODE-guest` *is* claiming the seat;
///   CloudKit refuses to create the same record twice, so exactly one phone can win it.
///
/// Records are only ever fetched by id, so there are no indexes to configure.
public struct CloudKitDuelService: DuelService {
    public static let containerID = "iCloud.com.leonascim.gosma"

    static let maxAttempts = 3
    /// If the server asks for more patience than this, give up and let a later sync handle it.
    static let longestRetryDelay: TimeInterval = 5

    private let store: any RecordStore
    private let makeCode: @Sendable () -> String
    private let sleep: @Sendable (TimeInterval) async throws -> Void

    public init() {
        self.init(store: PublicDatabaseStore())
    }

    init(
        store: any RecordStore,
        makeCode: @escaping @Sendable () -> String = InviteCode.random,
        sleep: @escaping @Sendable (TimeInterval) async throws -> Void = { try await Task.sleep(for: .seconds($0)) }
    ) {
        self.store = store
        self.makeCode = makeCode
        self.sleep = sleep
    }

    // MARK: DuelService

    public func create(rules: DuelRules, host: Fighter) async throws(DuelServiceError) -> Duel {
        try await mappingErrors {
            try await requireAccount()
            for _ in 0..<Self.maxAttempts {
                let code = makeCode()
                let seat = RecordCoding.fighterID(code, .guest)
                // A seat that is taken before the duel exists: squatted, or left over from a cancelled one.
                guard try await retrying({ try await store.records(for: [seat]) }).isEmpty else { continue }
                let hostRecord = try RecordCoding.newFighter(host, code: code, side: .host)
                let duelRecord = try RecordCoding.newDuel(code: code, rules: rules, createdAt: .now)
                do {
                    try await save(hostRecord)
                    try await save(duelRecord)
                } catch let error as CKError where error.code == .serverRecordChanged {
                    continue // Someone already has this code.
                }
                return try RecordCoding.duel(code: code, duel: duelRecord, host: hostRecord, guest: nil)
            }
            throw DuelServiceError.unknown("No free invite code")
        }
    }

    public func fetch(code: String) async throws(DuelServiceError) -> Duel {
        try await mappingErrors {
            try await records(code: code).decoded()
        }
    }

    public func join(code: String, as guest: Fighter) async throws(DuelServiceError) -> Duel {
        try await mappingErrors {
            try await requireAccount()
            var seats = try await records(code: code)
            if try await store.isMine(seats.duel) { throw DuelServiceError.cannotJoinOwnDuel }

            if seats.guest == nil {
                let seat = try RecordCoding.newFighter(guest, code: seats.code, side: .guest)
                do {
                    try await save(seat)
                    seats.guest = seat
                    return try seats.decoded()
                } catch let error as CKError where error.code == .serverRecordChanged {
                    seats = try await records(code: code)
                }
            }
            // The seat is taken. If it is ours, an earlier attempt worked but we never heard back.
            guard let taken = seats.guest, try await store.isMine(taken) else { throw DuelServiceError.alreadyTaken }
            return try seats.decoded()
        }
    }

    public func publish(_ fighter: Fighter, side: Side, code: String) async throws(DuelServiceError) {
        try await mappingErrors {
            try await requireAccount()
            for _ in 0..<Self.maxAttempts {
                let seats = try await records(code: code)
                guard let record = side == .host ? seats.host : seats.guest else { throw DuelServiceError.notFound }
                let published = try RecordCoding.fighter(from: record, rules: seats.rules())
                var merged = fighter
                merged.merge(published.hits)
                merged.hits = merged.hitsInOrder // The order `published` comes in, so equal means equal.
                merged.forfeitedAt = [published.forfeitedAt, fighter.forfeitedAt].compactMap(\.self).min()
                guard merged != published else { return }

                try RecordCoding.write(merged, to: record)
                do {
                    return try await save(record)
                } catch let error as CKError where error.code == .serverRecordChanged {
                    continue // Written meanwhile, by a background sync for instance: merge again.
                }
            }
            throw DuelServiceError.offline
        }
    }

    public func cancel(code: String) async throws(DuelServiceError) {
        try await mappingErrors {
            try await requireAccount()
            let code = try normalized(code)
            // Sitting down ourselves is what cancels: CloudKit lets exactly one phone create that record.
            let seat = RecordCoding.cancelledSeat(code: code)
            do {
                try await save(seat)
            } catch let error as CKError where error.code == .serverRecordChanged {
                let taken = try await retrying { try await store.records(for: [seat.recordID])[seat.recordID] }
                guard let taken else { throw DuelServiceError.offline }
                guard try await store.isMine(taken) else { throw DuelServiceError.alreadyTaken }
            }
            // The duel goes first: without it the code is dead, even if the second delete fails.
            for id in [RecordCoding.duelID(code), RecordCoding.fighterID(code, .host)] {
                do {
                    try await retrying { try await store.delete(id) }
                } catch let error as CKError where error.code == .unknownItem {
                    continue // Already gone, from a cancel whose answer got lost.
                }
            }
        }
    }

    // MARK: Building blocks

    private struct Seats {
        let code: String
        let duel: CKRecord
        let host: CKRecord
        var guest: CKRecord?

        func rules() throws(DuelServiceError) -> DuelRules { try RecordCoding.rules(from: duel, code: code) }

        func decoded() throws(DuelServiceError) -> Duel {
            try RecordCoding.duel(code: code, duel: duel, host: host, guest: guest)
        }
    }

    private func records(code: String) async throws -> Seats {
        let code = try normalized(code)
        let (duelID, hostID) = (RecordCoding.duelID(code), RecordCoding.fighterID(code, .host))
        let guestID = RecordCoding.fighterID(code, .guest)
        let found = try await retrying { try await store.records(for: [duelID, hostID, guestID]) }
        guard let duel = found[duelID], let host = found[hostID] else { throw DuelServiceError.notFound }
        if let guest = found[guestID], RecordCoding.isCancelled(guest) { throw DuelServiceError.notFound }
        return Seats(code: code, duel: duel, host: host, guest: found[guestID])
    }

    private func normalized(_ code: String) throws(DuelServiceError) -> String {
        guard let code = InviteCode.normalize(code) else { throw .notFound }
        return code
    }

    private func save(_ record: CKRecord) async throws {
        try await retrying { try await store.save(record) }
    }

    /// Asked before every write, because CloudKit's own answer to a signed-out user is slow and vague.
    /// Reading needs no account.
    private func requireAccount() async throws {
        switch try await store.accountStatus() {
        case .available, .couldNotDetermine: return
        case .noAccount, .restricted, .temporarilyUnavailable: throw DuelServiceError.notSignedIn
        @unknown default: return
        }
    }

    private func retrying<R: Sendable>(_ operation: @Sendable () async throws -> R) async throws -> R {
        for _ in 1..<Self.maxAttempts {
            do {
                return try await operation()
            } catch let error as CKError {
                guard let delay = error.retryDelay, delay <= Self.longestRetryDelay else { throw error }
                try await sleep(delay)
            }
        }
        return try await operation()
    }

    private func mappingErrors<R>(_ body: () async throws -> R) async throws(DuelServiceError) -> R {
        do {
            return try await body()
        } catch {
            throw DuelServiceError(error)
        }
    }
}
