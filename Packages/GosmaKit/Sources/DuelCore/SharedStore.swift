import Foundation

/// Files in the App Group. The app writes the config and the extension writes the hits, so they
/// don't race. The one exception: the extension replaces the config to recover from false marks.
public struct SharedStore: Sendable {
    public static let appGroup = "group.com.leonascim.gosma"

    private let directory: URL

    public init(directory: URL) {
        self.directory = directory
    }

    /// Nil when the App Group entitlement is missing.
    public static func appGroupStore() -> SharedStore? {
        FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: appGroup).map(SharedStore.init)
    }

    // MARK: Written by the app

    public func saveConfig(_ config: MonitorConfig) throws { try write(config, to: "monitor.json") }
    public func loadConfig() -> MonitorConfig? { read("monitor.json") }
    public func clearConfig() { try? FileManager.default.removeItem(at: url("monitor.json")) }

    // MARK: Written by the monitor extension

    public func hits(duelID: String) -> [Hit] { (try? loadHits(duelID)) ?? [] }

    /// Stores the hits for a usage mark and returns the new ones.
    @discardableResult
    public func recordHits(reaching index: Int, at now: Date = .now) throws -> [Hit] {
        guard let config = loadConfig() else { return [] }
        let existing = try loadHits(config.duelID)
        let new = HitRecorder.newHits(reaching: index, at: now, config: config, existing: existing)
        if !new.isEmpty {
            let files = Self.hitsFiles(config.duelID)
            try write(existing + new, to: files[0])
            try? write(existing + new, to: files[1])
        }
        return new
    }

    /// See `HitRecorder.isFalseMark`. An unreadable hits file is no proof of anything.
    public func isFalseMark(_ index: Int, at now: Date = .now) -> Bool {
        guard let config = loadConfig(), let existing = try? loadHits(config.duelID) else { return false }
        return HitRecorder.isFalseMark(index, at: now, config: config, existing: existing)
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

    // MARK: -

    private func url(_ name: String) -> URL { directory.appending(path: name) }

    private func read<T: Decodable>(_ name: String) -> T? {
        guard let data = try? Data(contentsOf: url(name)) else { return nil }
        return try? JSONDecoder().decode(T.self, from: data)
    }

    private func write(_ value: some Encodable, to name: String) throws {
        try JSONEncoder().encode(value).write(to: url(name), options: .atomic)
    }
}
