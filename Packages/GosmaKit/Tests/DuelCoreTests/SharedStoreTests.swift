import Foundation
import Testing
@testable import DuelCore

@Suite final class SharedStoreTests {
    let directory = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
    let store: SharedStore
    let start = Calendar.current.date(from: DateComponents(year: 2026, month: 12, day: 22, hour: 9))!
    let rules = DuelRules(minutesPerHit: 5)

    init() throws {
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        store = SharedStore(directory: directory)
        try store.save(DamageTimer(duelID: "D", rules: rules))
    }
    deinit { try? FileManager.default.removeItem(at: directory) }

    /// A whole timer's worth of minutes, `hours` into the day.
    @discardableResult
    private func takeHit(hour: Double) throws -> DamageTimer.Reaction? {
        let opened = start + hour * 3600
        let pass = try #require(try store.updateTimer { $0.openPass(at: opened) })
        return try (1...5).map { try store.reach($0, passID: pass.id, at: opened + Double($0) * 60)?.reaction }.last!
    }
    private var hitsFile: URL { directory.appending(path: "hits-D.json") }

    @Test func `a hit is stored and the timer moves on`() throws {
        try takeHit(hour: 0)
        #expect(store.hits(duelID: "D").count == 1)
        #expect(store.timer()?.pass == nil)
        store.clearTimer()
        #expect(store.timer() == nil)
        #expect(try store.reach(1, passID: "x", at: start) == nil)
        #expect(store.hits(duelID: "D").count == 1)
    }

    @Test func `another duel starts with no hits`() throws {
        try takeHit(hour: 0)
        try store.save(DamageTimer(duelID: "E", rules: rules))
        #expect(store.hits(duelID: "E").isEmpty)
        try takeHit(hour: 1)
        #expect(store.hits(duelID: "E").count == 1 && store.hits(duelID: "D").count == 1)
    }

    @Test(arguments: ["", "[{\"id\":\"2026-", "null"])
    func `a damaged hits file does not give health back`(damage: String) throws {
        try takeHit(hour: 0)
        try takeHit(hour: 1)
        try Data(damage.utf8).write(to: hitsFile)
        #expect(store.hits(duelID: "D").count == 2)
        try takeHit(hour: 2)
        #expect(store.hits(duelID: "D").count == 3)
    }

    /// As before the first unlock, when the files exist but iOS won't open them.
    @Test func `a hit that can't be stored isn't forgotten`() throws {
        try takeHit(hour: 0)
        try FileManager.default.setAttributes([.posixPermissions: 0], ofItemAtPath: hitsFile.path)
        #expect(throws: (any Error).self) { try takeHit(hour: 1) }
        try FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: hitsFile.path)
        #expect(store.hits(duelID: "D").count == 1)
        let pass = try #require(store.timer()?.pass)
        _ = try store.reach(5, passID: pass.id, at: start + 3600 + 301)
        #expect(store.hits(duelID: "D").count == 2)
    }

    @Test func `the app and its extensions don't overwrite each other`() async throws {
        await withTaskGroup { group in
            for _ in 0..<40 {
                group.addTask { [store, start] in
                    _ = try? store.updateTimer { timer in
                        let used = timer.lastUse.map { $0.timeIntervalSince(start) } ?? 0
                        timer.openPass(at: start + used + 1)
                    }
                }
            }
        }
        #expect(store.timer()?.lastUse == start + 40)
    }

    @Test func `a knock is answered once, and not much later`() throws {
        try store.leaveKnock(.init(date: start, app: Data([1])))
        #expect(store.takeKnock(at: start + 60)?.app == Data([1]))
        #expect(store.takeKnock(at: start + 60) == nil)
        try store.leaveKnock(.init(date: start))
        #expect(store.takeKnock(at: start + 600) == nil)
    }
}
