import CloudKit
import DuelCore

/// Each record carries one JSON `payload` field, so the CloudKit schema never has to be deployed
/// again when the model grows. Anyone with an iCloud account can write to a public database, so
/// everything read back is treated as untrusted.
enum RecordCoding {
    static let duelType = "Duel"
    static let fighterType = "Fighter"
    static let payloadKey = "payload"

    static let maxNameLength = 20
    static let fallbackName = "Rival"
    /// The longest possible duel is 20 hits; the rest is room for restarts.
    static let maxHits = 200
    static let maxHitIDLength = 64

    static func duelID(_ code: String) -> CKRecord.ID { CKRecord.ID(recordName: "duel-\(code)") }
    static func fighterID(_ code: String, _ side: Side) -> CKRecord.ID {
        CKRecord.ID(recordName: "\(code)-\(side.rawValue)")
    }

    // MARK: Writing

    static func newDuel(code: String, rules: DuelRules, createdAt: Date) throws -> CKRecord {
        let record = CKRecord(recordType: duelType, recordID: duelID(code))
        record[payloadKey] = try JSONEncoder().encode(DuelPayload(rules: rules, createdAt: createdAt))
        return record
    }

    static func newFighter(_ fighter: Fighter, code: String, side: Side) throws -> CKRecord {
        let record = CKRecord(recordType: fighterType, recordID: fighterID(code, side))
        try write(fighter, to: record)
        return record
    }

    static func write(_ fighter: Fighter, to record: CKRecord) throws {
        var fighter = fighter
        fighter.name = cleanName(fighter.name)
        record[payloadKey] = try JSONEncoder().encode(fighter)
    }

    /// An empty record in the guest's seat: the host took the invite back.
    static func cancelledSeat(code: String) -> CKRecord {
        CKRecord(recordType: fighterType, recordID: fighterID(code, .guest))
    }
    static func isCancelled(_ seat: CKRecord) -> Bool { seat[payloadKey] == nil }

    // MARK: Reading

    static let maxPayload = 64 * 1024
    /// Any date a real phone could write; beyond it, formatting a duration traps.
    static let plausible = Date(timeIntervalSince1970: 1_700_000_000)...Date(timeIntervalSince1970: 7_000_000_000)
    static func plausible(_ date: Date) -> Date { min(max(date, plausible.lowerBound), plausible.upperBound) }

    static func rules(from duel: CKRecord, code: String) throws(DuelServiceError) -> DuelRules {
        guard let payload: DuelPayload = payload(of: duel) else { throw .unknown("Malformed duel \(code)") }
        return payload.rules.clamped
    }

    static func duel(code: String, duel: CKRecord, host: CKRecord, guest: CKRecord?) throws(DuelServiceError) -> Duel {
        guard let payload: DuelPayload = payload(of: duel) else { throw .unknown("Malformed duel \(code)") }
        let rules = payload.rules.clamped
        return Duel(
            id: code, rules: rules, createdAt: plausible(payload.createdAt),
            host: try fighter(from: host, rules: rules),
            guest: try guest.map { record throws(DuelServiceError) in try fighter(from: record, rules: rules) }
        )
    }

    static func fighter(from record: CKRecord, rules: DuelRules) throws(DuelServiceError) -> Fighter {
        guard let payload: FighterPayload = payload(of: record) else {
            throw .unknown("Malformed fighter \(record.recordID.recordName)")
        }
        var seen: Set<String> = []
        let hits = payload.hits
            .filter { $0.id.count <= maxHitIDLength && seen.insert($0.id).inserted }
            .sorted { ($0.date, $0.id) < ($1.date, $1.id) }
            .prefix(maxHits)
            .map { Hit(id: $0.id, date: plausible($0.date), damage: min(max($0.damage, 1), rules.maxHealth)) }
        return Fighter(
            id: payload.id, name: cleanName(payload.name), look: payload.look,
            hits: hits, isTracking: payload.isTracking, forfeitedAt: payload.forfeitedAt.map(plausible),
            rematch: payload.rematch.flatMap(InviteCode.normalize)
        )
    }

    private static func payload<T: Decodable>(of record: CKRecord) -> T? {
        (record[payloadKey] as? Data).flatMap { $0.count > maxPayload ? nil : $0 }.flatMap { try? JSONDecoder().decode(T.self, from: $0) }
    }

    static func cleanName(_ name: String) -> String {
        let visible = name.unicodeScalars.filter { $0.properties.generalCategory != .control && !$0.properties.isBidiControl }
        let short = String(String(visible).trimmingCharacters(in: .whitespaces).prefix(maxNameLength))
        // One Character can hide thousands of stacked accents.
        guard !short.isEmpty, short.unicodeScalars.count <= maxNameLength * 8 else { return fallbackName }
        return short
    }
}

private struct DuelPayload: Codable {
    let rules: DuelRules
    let createdAt: Date
}

/// Reads what `Fighter` encodes, but only insists on the id: anything else that is missing or
/// malformed falls back to a default instead of making the whole duel unreadable.
private struct FighterPayload: Decodable {
    let id: UUID
    let name: String
    let look: SlimeLook
    let hits: [Hit]
    let isTracking: Bool
    let forfeitedAt: Date?
    let rematch: String?

    private enum CodingKeys: CodingKey { case id, name, look, hits, isTracking, forfeitedAt, rematch }

    init(from decoder: any Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        id = try values.decode(UUID.self, forKey: .id)
        name = (try? values.decode(String.self, forKey: .name)) ?? ""
        look = (try? values.decode(SlimeLook.self, forKey: .look)) ?? SlimeLook()
        hits = ((try? values.decode([Lenient<Hit>].self, forKey: .hits)) ?? []).compactMap(\.value)
        isTracking = (try? values.decode(Bool.self, forKey: .isTracking)) ?? false
        forfeitedAt = try? values.decode(Date.self, forKey: .forfeitedAt)
        rematch = try? values.decode(String.self, forKey: .rematch)
    }
}

/// Lets one bad element drop out without taking the array with it.
private struct Lenient<Value: Decodable>: Decodable {
    let value: Value?
    init(from decoder: any Decoder) throws { value = try? Value(from: decoder) }
}

private extension DuelRules {
    /// Rules nobody could have picked in the app would mean endless duels or thousands of iOS events.
    var clamped: DuelRules {
        func clamp(_ value: Int, to choices: [Int]) -> Int { min(max(value, choices.min()!), choices.max()!) }
        return DuelRules(
            maxHealth: clamp(maxHealth, to: Self.healthChoices),
            minutesPerHit: clamp(minutesPerHit, to: Self.minuteChoices),
            damagePerHit: clamp(damagePerHit, to: Self.damageChoices),
            cooldownMinutes: clamp(cooldownMinutes, to: Self.cooldownChoices)
        )
    }
}
