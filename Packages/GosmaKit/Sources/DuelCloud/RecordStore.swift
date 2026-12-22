import CloudKit

/// The slice of CloudKit the duel needs. Failures are CloudKit's own errors, so an in-memory
/// store can exercise exactly the paths the real server takes.
protocol RecordStore: Sendable {
    func accountStatus() async throws -> CKAccountStatus
    /// Records that don't exist are simply absent from the result.
    func records(for ids: [CKRecord.ID]) async throws -> [CKRecord.ID: CKRecord]
    /// Fails with `CKError.serverRecordChanged` when the server holds a version `record` didn't start from,
    /// which includes creating a record that already exists.
    func save(_ record: CKRecord) async throws
    func delete(_ id: CKRecord.ID) async throws
    /// Whether the signed-in iCloud user created this record.
    func isMine(_ record: CKRecord) async throws -> Bool
}

struct PublicDatabaseStore: RecordStore {
    /// A lazy global on purpose: creating a container traps when the iCloud entitlement is missing,
    /// so it must not happen before the player actually goes online.
    private static let container = CKContainer(identifier: CloudKitDuelService.containerID)

    /// CloudKit's own resource timeout is seven days. Players are looking at a spinner.
    private static let configuration = {
        let configuration = CKOperation.Configuration()
        configuration.qualityOfService = .userInitiated
        configuration.timeoutIntervalForRequest = 10
        configuration.timeoutIntervalForResource = 20
        return configuration
    }()

    func accountStatus() async throws -> CKAccountStatus {
        try await Self.container.accountStatus()
    }

    func records(for ids: [CKRecord.ID]) async throws -> [CKRecord.ID: CKRecord] {
        let results = try await withDatabase { try await $0.records(for: ids) }
        return try results.compactMapValues { result in
            do {
                return try result.get()
            } catch let error as CKError where error.code == .unknownItem {
                return nil
            }
        }
    }

    func save(_ record: CKRecord) async throws {
        _ = try await withDatabase { try await $0.save(record) }
    }

    func delete(_ id: CKRecord.ID) async throws {
        _ = try await withDatabase { try await $0.deleteRecord(withID: id) }
    }

    func isMine(_ record: CKRecord) async throws -> Bool {
        guard let creator = record.creatorUserRecordID?.recordName else { return false }
        if creator == CKCurrentUserDefaultName { return true }
        return try await Self.container.userRecordID().recordName == creator
    }

    private func withDatabase<R: Sendable>(_ body: @Sendable (CKDatabase) async throws -> R) async throws -> R {
        try await Self.container.publicCloudDatabase.configuredWith(configuration: Self.configuration, body: body)
    }
}
