import DuelCore
import Foundation
import os

struct SavedState: Codable, Hashable {
    /// A last word (such as a forfeit) that didn't reach the rival before the player moved on.
    struct Parcel: Codable, Hashable {
        let fighter: Fighter
        let side: Side
        let code: String
    }

    var profile: Profile?
    var match: Match?
    var outbox: [Parcel] = []

    init(profile: Profile? = nil, match: Match? = nil) {
        self.profile = profile
        self.match = match
    }

    /// Each part is read on its own, so a damaged duel doesn't cost the player their slime.
    init(from decoder: any Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        profile = try? values.decode(Profile.self, forKey: .profile)
        match = try? values.decode(Match.self, forKey: .match)
        outbox = (try? values.decode([Parcel].self, forKey: .outbox)) ?? []
        if let loaded = match, loaded.duel[loaded.side] == nil { match = nil }
    }
}

struct StateStore {
    private let file: URL

    init(directory: URL = .applicationSupportDirectory) {
        file = directory.appending(path: "gosma.json")
    }

    func load() -> SavedState {
        guard let data = try? Data(contentsOf: file) else { return SavedState() }
        do {
            return try JSONDecoder().decode(SavedState.self, from: data)
        } catch {
            Logger.app.error("Unreadable state, starting fresh: \(error)")
            return SavedState()
        }
    }

    func save(_ state: SavedState) {
        do {
            try FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
            try JSONEncoder().encode(state).write(to: file, options: .atomic)
        } catch {
            Logger.app.error("Couldn't save state: \(error)")
        }
    }
}

extension Logger {
    nonisolated static let app = Logger(subsystem: "com.leonascim.gosma", category: "app")
}
