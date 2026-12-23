import Foundation

public struct DuelRules: Codable, Hashable, Sendable {
    public static let minuteChoices = [5, 10, 15, 30, 60]
    public static let damageChoices = [10, 20, 25, 50]
    public static let healthChoices = [50, 100, 200]
    public static let cooldownChoices = [15, 30, 60]

    public var maxHealth: Int
    /// Minutes inside the chosen apps that cost one hit.
    public var minutesPerHit: Int
    public var damagePerHit: Int
    /// Minutes away from the chosen apps that make the countdown to the next hit start over.
    /// Too short, and anyone can stop a minute before every hit and never lose.
    public var cooldownMinutes: Int

    public init(maxHealth: Int = 100, minutesPerHit: Int = 15, damagePerHit: Int = 10, cooldownMinutes: Int = 30) {
        // Rules also arrive from the network; never let them divide by zero.
        self.maxHealth = max(1, maxHealth)
        self.minutesPerHit = max(1, minutesPerHit)
        self.damagePerHit = max(1, damagePerHit)
        self.cooldownMinutes = max(1, cooldownMinutes)
    }

    public init(from decoder: any Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        self.init(
            maxHealth: try values.decode(Int.self, forKey: .maxHealth),
            minutesPerHit: try values.decode(Int.self, forKey: .minutesPerHit),
            damagePerHit: try values.decode(Int.self, forKey: .damagePerHit),
            cooldownMinutes: try values.decodeIfPresent(Int.self, forKey: .cooldownMinutes) ?? 30
        )
    }

    public var hitsToKnockout: Int {
        (maxHealth + damagePerHit - 1) / damagePerHit
    }
}

/// One loss of health, caused by `minutesPerHit` minutes in the chosen apps.
public struct Hit: Codable, Hashable, Identifiable, Sendable {
    public let id: String
    public let date: Date
    public let damage: Int

    public init(id: String, date: Date, damage: Int) {
        self.id = id
        self.date = date
        self.damage = damage
    }
}

public struct Fighter: Codable, Hashable, Identifiable, Sendable {
    public let id: UUID
    public var name: String
    public var look: SlimeLook
    /// Hits this fighter has *taken*.
    public var hits: [Hit]
    /// False while Screen Time isn't watching this player, so the rival can tell.
    public var isTracking: Bool
    public var forfeitedAt: Date?
    /// The code of the invite this player created for a rematch, once the duel is over.
    public var rematch: String?

    public init(
        id: UUID = UUID(), name: String, look: SlimeLook,
        hits: [Hit] = [], isTracking: Bool = false, forfeitedAt: Date? = nil, rematch: String? = nil
    ) {
        self.id = id
        self.name = name
        self.look = look
        self.hits = hits
        self.isTracking = isTracking
        self.forfeitedAt = forfeitedAt
        self.rematch = rematch
    }

    public var hitsInOrder: [Hit] {
        hits.sorted { ($0.date, $0.id) < ($1.date, $1.id) }
    }

    public func health(under rules: DuelRules) -> Int {
        guard forfeitedAt == nil else { return 0 }
        return max(0, rules.maxHealth - hits.reduce(0) { $0 + $1.damage })
    }

    /// The moment health reached zero, or nil while still standing.
    public func knockoutDate(under rules: DuelRules) -> Date? {
        var taken = 0
        var fatal: Date?
        for hit in hitsInOrder {
            taken += hit.damage
            if taken >= rules.maxHealth {
                fatal = hit.date
                break
            }
        }
        return [fatal, forfeitedAt].compactMap(\.self).min()
    }

    /// Adds hits not present yet. Safe to call repeatedly with the same hits.
    public mutating func merge(_ incoming: [Hit]) {
        var known = Set(hits.map(\.id))
        hits.append(contentsOf: incoming.filter { known.insert($0.id).inserted })
    }
}

public enum Side: String, Codable, Sendable, CaseIterable {
    case host, guest
    public var opponent: Side { self == .host ? .guest : .host }
}

public struct Duel: Codable, Hashable, Identifiable, Sendable {
    public enum Phase: Hashable, Sendable {
        case waitingForRival
        case active
        /// `winner` is nil only when both fell at the very same instant.
        case finished(winner: Side?)
    }

    /// The invite code. Practice duels use a local id instead.
    public let id: String
    public var rules: DuelRules
    public var createdAt: Date
    public var host: Fighter
    public var guest: Fighter?

    public init(id: String, rules: DuelRules, createdAt: Date, host: Fighter, guest: Fighter? = nil) {
        self.id = id
        self.rules = rules
        self.createdAt = createdAt
        self.host = host
        self.guest = guest
    }

    public subscript(side: Side) -> Fighter? {
        get { side == .host ? host : guest }
        set {
            switch side {
            case .host: if let newValue { host = newValue }
            case .guest: guest = newValue
            }
        }
    }

    /// Last one standing wins. If both have fallen, whoever fell *later* wins, so the result
    /// is the same no matter which phone synced first.
    public var phase: Phase {
        guard let guest else { return .waitingForRival }
        switch (host.knockoutDate(under: rules), guest.knockoutDate(under: rules)) {
        case (nil, nil): return .active
        case (_?, nil): return .finished(winner: .guest)
        case (nil, _?): return .finished(winner: .host)
        case let (hostFell?, guestFell?):
            if hostFell == guestFell { return .finished(winner: nil) }
            return .finished(winner: hostFell > guestFell ? .host : .guest)
        }
    }

    public var isOver: Bool {
        if case .finished = phase { true } else { false }
    }
}
