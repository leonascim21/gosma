import CloudKit
import Foundation
@testable import DuelCloud

/// Stands in for the public database: optimistic locking, creator-only writes and injected failures.
actor InMemoryCloud {
    private struct Row {
        var record: CKRecord
        var version: Int
        let creator: String
    }

    /// Plays the part of CloudKit's change tag. Nil on records that were never fetched.
    private static let versionKey = "fakeVersion"

    private var rows: [String: Row] = [:]
    private var saveFailures: [CKError] = []
    private var answersLost = 0
    private var beforeSave: (@Sendable () async throws -> Void)?
    private(set) var saveCount = 0

    var names: Set<String> { Set(rows.keys) }

    // MARK: Test controls

    func failNextSaves(with errors: CKError...) { saveFailures = errors }
    /// The next save works, but the phone never hears back.
    func loseNextAnswer() { answersLost = 1 }
    /// Runs once, right before the next save reaches the server.
    func beforeNextSave(_ action: @escaping @Sendable () async throws -> Void) { beforeSave = action }
    func overwritePayload(of name: String, with payload: Data) { rows[name]?.record["payload"] = payload }
    func remove(_ name: String) { rows[name] = nil }

    // MARK: Database

    func records(for ids: [CKRecord.ID]) -> [CKRecord.ID: CKRecord] {
        var found: [CKRecord.ID: CKRecord] = [:]
        for id in ids {
            guard let row = rows[id.recordName] else { continue }
            let copy = row.record.copy() as! CKRecord
            copy[Self.versionKey] = row.version
            found[id] = copy
        }
        return found
    }

    func save(_ record: CKRecord, by user: String) async throws {
        if let action = beforeSave {
            beforeSave = nil
            try await action()
        }
        saveCount += 1
        if !saveFailures.isEmpty { throw saveFailures.removeFirst() }
        let name = record.recordID.recordName
        let existing = rows[name]
        guard record[Self.versionKey] as? Int == existing?.version else { throw CKError(.serverRecordChanged) }
        if let existing, existing.creator != user { throw CKError(.permissionFailure) }
        rows[name] = Row(
            record: record.copy() as! CKRecord, version: (existing?.version ?? 0) + 1, creator: existing?.creator ?? user
        )
        if answersLost > 0 {
            answersLost -= 1
            throw CKError(.networkFailure)
        }
    }

    func delete(_ id: CKRecord.ID, by user: String) throws {
        guard let row = rows[id.recordName] else { throw CKError(.unknownItem) }
        guard row.creator == user else { throw CKError(.permissionFailure) }
        rows[id.recordName] = nil
    }

    func creator(of record: CKRecord) -> String? { rows[record.recordID.recordName]?.creator }
}

/// The same cloud seen from one player's phone.
struct Phone: RecordStore {
    let cloud: InMemoryCloud
    let user: String
    var account: CKAccountStatus = .available

    func accountStatus() async throws -> CKAccountStatus { account }
    func records(for ids: [CKRecord.ID]) async throws -> [CKRecord.ID: CKRecord] { await cloud.records(for: ids) }
    func save(_ record: CKRecord) async throws { try await cloud.save(record, by: user) }
    func delete(_ id: CKRecord.ID) async throws { try await cloud.delete(id, by: user) }
    func isMine(_ record: CKRecord) async throws -> Bool { await cloud.creator(of: record) == user }
}

extension CKError {
    init(_ code: CKError.Code, userInfo: [String: Any] = [:]) {
        self.init(_nsError: NSError(domain: CKErrorDomain, code: code.rawValue, userInfo: userInfo))
    }
}
