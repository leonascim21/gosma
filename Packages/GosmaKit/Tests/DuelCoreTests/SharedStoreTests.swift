import Foundation
import Testing
@testable import DuelCore

@Suite final class SharedStoreTests {
    let directory = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
    let store: SharedStore
    /// Long enough into the day for every mark below to be plausible.
    let start = Calendar.current.date(from: DateComponents(year: 2026, month: 12, day: 22, hour: 9))!

    init() throws {
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        store = SharedStore(directory: directory)
        try store.saveConfig(MonitorConfig(duelID: "D", startedAt: start, rules: DuelRules(minutesPerHit: 5)))
    }
    deinit { try? FileManager.default.removeItem(at: directory) }

    private func record(_ index: Int) throws -> [Hit] { try store.recordHits(reaching: index, at: start + Double(index) * 300) }
    private var hitsFile: URL { directory.appending(path: "hits-D.json") }

    @Test func `config and hits survive a round trip`() throws {
        #expect(try record(1).count == 1)
        #expect(try record(1).isEmpty)
        #expect(store.hits(duelID: "D").count == 1)
        store.clearConfig()
        #expect(store.loadConfig() == nil)
        #expect(try record(2).isEmpty)
        #expect(store.hits(duelID: "D").count == 1)
    }

    @Test func `another duel starts with no hits`() throws {
        _ = try record(1)
        try store.saveConfig(MonitorConfig(duelID: "E", startedAt: start, rules: DuelRules(minutesPerHit: 5)))
        #expect(store.hits(duelID: "E").isEmpty)
        #expect(try record(1).count == 1)
        #expect(store.hits(duelID: "D").count == 1)
    }

    @Test func `watching again after a pause adds to the same hits`() throws {
        _ = try record(1)
        try store.saveConfig(MonitorConfig(duelID: "D", startedAt: start + 3600, rules: DuelRules(minutesPerHit: 5)))
        #expect(try store.recordHits(reaching: 1, at: start + 3900).count == 1)
        #expect(store.hits(duelID: "D").count == 2)
    }

    @Test(arguments: ["", "[{\"id\":\"2026-", "null"])
    func `a damaged hits file does not give health back`(damage: String) throws {
        _ = try record(1)
        _ = try record(2)
        try Data(damage.utf8).write(to: hitsFile)
        #expect(store.hits(duelID: "D").count == 2)
        #expect(try record(3).count == 1)
        #expect(store.hits(duelID: "D").count == 3)
    }

    /// As before the first unlock, when the files exist but iOS won't open them.
    @Test func `a locked hits file is left alone`() throws {
        _ = try record(1)
        try FileManager.default.setAttributes([.posixPermissions: 0], ofItemAtPath: hitsFile.path)
        #expect(throws: (any Error).self) { try record(2) }
        try FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: hitsFile.path)
        #expect(store.hits(duelID: "D").count == 1)
        #expect(try record(3).count == 2)
    }

    @Test func `a damaged config records nothing`() throws {
        try Data("{".utf8).write(to: directory.appending(path: "monitor.json"))
        #expect(store.loadConfig() == nil)
        #expect(try record(1).isEmpty)
    }
}
