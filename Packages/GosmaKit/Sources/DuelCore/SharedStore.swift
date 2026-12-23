import Foundation

/// Files in the App Group, shared by the app and its extensions.
public struct SharedStore: Sendable {
    public static let appGroup = "group.com.leonascim.gosma"
    /// A picture of the player's slime for the block screen, which can't draw.
    public static let portraitFile = "portrait.png"

    private let directory: URL

    public init(directory: URL) {
        self.directory = directory
    }

    /// Nil when the App Group entitlement is missing.
    public static func appGroupStore() -> SharedStore? {
        FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: appGroup).map(SharedStore.init)
    }

    // MARK: The timer

    public func timer() -> DamageTimer? { read("timer.json") }
    public func save(_ timer: DamageTimer) throws { try locked { try write(timer, to: "timer.json") } }
    public func clearTimer() { try? locked { try FileManager.default.removeItem(at: url("timer.json")) } }

    /// Changes the timer while no other process can. Nil when there is no timer.
    public func updateTimer<R>(_ change: (inout DamageTimer) throws -> R) throws -> R? {
        try locked {
            guard var timer = timer() else { return nil }
            let before = timer
            let result = try change(&timer)
            if timer != before { try write(timer, to: "timer.json") }
            return result
        }
    }

    // MARK: Hits

    public func hits(duelID: String) -> [Hit] { (try? loadHits(duelID)) ?? [] }

    /// Counts a mark and, when it is a hit, stores it before the timer moves on. The timer comes back as it was left.
    public func reach(_ mark: Int, passID: String, at now: Date = .now) throws -> (reaction: DamageTimer.Reaction, timer: DamageTimer)? {
        try updateTimer { timer in
            let reaction = timer.reach(mark, passID: passID, at: now)
            if case .hit(let hit) = reaction { try add(hit, duelID: timer.duelID) }
            return (reaction, timer)
        }
    }

    private func add(_ hit: Hit, duelID: String) throws {
        let hits = try loadHits(duelID) + [hit]
        let files = Self.hitsFiles(duelID)
        try write(hits, to: files[0])
        try? write(hits, to: files[1])
    }

    /// The second is a spare: a damaged file must not give health back.
    private static func hitsFiles(_ duelID: String) -> [String] { ["hits-\(duelID).json", "hits-\(duelID).backup.json"] }

    /// Throws when a file is there but iOS won't open it, so that nobody mistakes it for "no hits"
    /// and writes over it.
    private func loadHits(_ duelID: String) throws -> [Hit] {
        for name in Self.hitsFiles(duelID) {
            do {
                let data = try Data(contentsOf: url(name))
                if let hits = try? JSONDecoder().decode([Hit].self, from: data) { return hits }
            } catch CocoaError.fileReadNoSuchFile {
                continue
            }
        }
        return []
    }

    // MARK: Knocks

    /// Someone asked to be let in on the block screen, which can only pass a note to the app.
    public struct Knock: Codable, Hashable, Sendable {
        public let date: Date
        /// The app they tapped, as an opaque Screen Time token. Nil for a website or a whole category.
        public let app: Data?

        public init(date: Date = .now, app: Data? = nil) {
            self.date = date
            self.app = app
        }
    }

    /// An old knock is forgotten: whoever knocked has moved on.
    static let knockLifetime: TimeInterval = 5 * 60

    public func leaveKnock(_ knock: Knock) throws { try write(knock, to: "knock.json") }

    /// Reads the note and throws it away.
    public func takeKnock(at now: Date = .now) -> Knock? {
        let knock: Knock? = read("knock.json")
        try? FileManager.default.removeItem(at: url("knock.json"))
        guard let knock, abs(now.timeIntervalSince(knock.date)) < Self.knockLifetime else { return nil }
        return knock
    }

    // MARK: The slime

    /// How the player's slime looks, for whoever draws it outside the app.
    public var look: SlimeLook { read("look.json") ?? SlimeLook() }
    public func save(_ look: SlimeLook) throws { try write(look, to: "look.json") }

    // MARK: Anything else the app and its extensions pass around

    public func saveFile(_ data: Data, as name: String) throws { try data.write(to: url(name), options: .atomic) }
    public func file(_ name: String) -> Data? { try? Data(contentsOf: url(name)) }

    // MARK: -

    private func url(_ name: String) -> URL { directory.appending(path: name) }

    private func read<T: Decodable>(_ name: String) -> T? {
        guard let data = try? Data(contentsOf: url(name)) else { return nil }
        return try? JSONDecoder().decode(T.self, from: data)
    }

    private func write(_ value: some Encodable, to name: String) throws {
        try JSONEncoder().encode(value).write(to: url(name), options: .atomic)
    }

    /// Keeps the app and the extensions from changing the timer at the same moment. Only ever held for
    /// a read and a write: iOS kills an app that is suspended while holding a lock on a shared file.
    private func locked<R>(_ body: () throws -> R) throws -> R {
        let file = open(url("timer.lock").path, O_CREAT | O_RDWR, 0o644)
        guard file >= 0 else { throw CocoaError(.fileWriteNoPermission) }
        defer { close(file) }
        guard flock(file, LOCK_EX) == 0 else { throw CocoaError(.fileLocking) }
        defer { flock(file, LOCK_UN) }
        return try body()
    }
}
