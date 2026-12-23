import CloudKit
import DuelCore
import Foundation
import Synchronization
import Testing
@testable import DuelCloud

struct CloudKitDuelServiceTests {
    let cloud = InMemoryCloud()
    let rules = DuelRules(maxHealth: 100, minutesPerHit: 15, damagePerHit: 10)
    let ana = Fighter(name: "Ana", look: SlimeLook(color: .mint, hat: .crown), isTracking: true)
    let bia = Fighter(name: "Bia", look: SlimeLook(color: .cherry))

    func service(for user: String, account: CKAccountStatus = .available) -> CloudKitDuelService {
        CloudKitDuelService(store: Phone(cloud: cloud, user: user, account: account), sleep: { _ in })
    }

    func hit(_ id: String, at seconds: TimeInterval = 0) -> Hit {
        Hit(id: id, date: Date(timeIntervalSinceReferenceDate: 800_000_000 + seconds), damage: 10)
    }

    // MARK: Create and fetch

    @Test func `a created duel can be fetched by its code`() async throws {
        let created = try await service(for: "ana").create(rules: rules, host: ana)
        #expect(InviteCode.normalize(created.id) == created.id)
        #expect(created.host == ana)
        #expect(created.phase == .waitingForRival)
        #expect(await cloud.names == ["duel-\(created.id)", "\(created.id)-host"])

        let fetched = try await service(for: "bia").fetch(code: " \(created.id.lowercased()) ")
        #expect(fetched == created)
    }

    @Test func `a taken code is never reused`() async throws {
        let codes = Mutex(["AAAAAAAA", "AAAAAAAA", "BBBBBBBB"])
        let service = CloudKitDuelService(
            store: Phone(cloud: cloud, user: "ana"),
            makeCode: { codes.withLock { $0.removeFirst() } }, sleep: { _ in }
        )
        let first = try await service.create(rules: rules, host: ana)
        let second = try await service.create(rules: rules, host: bia)
        #expect(first.id == "AAAAAAAA")
        #expect(second.id == "BBBBBBBB")
        #expect(try await service.fetch(code: "AAAAAAAA").host == ana)
    }

    @Test func `a code whose seat is already taken is skipped`() async throws {
        let codes = Mutex(["AAAAAAAA", "BBBBBBBB"])
        try await cloud.save(RecordCoding.newFighter(bia, code: "AAAAAAAA", side: .guest), by: "mallory")
        let service = CloudKitDuelService(
            store: Phone(cloud: cloud, user: "ana"),
            makeCode: { codes.withLock { $0.removeFirst() } }, sleep: { _ in }
        )
        #expect(try await service.create(rules: rules, host: ana).id == "BBBBBBBB")
    }

    @Test(arguments: ["", "abc", "ZZZZZZZZ"])
    func `codes that lead nowhere are not found`(code: String) async {
        await #expect(throws: DuelServiceError.notFound) { try await service(for: "ana").fetch(code: code) }
    }

    @Test func `a half created duel is not found`() async throws {
        let duel = try await service(for: "ana").create(rules: rules, host: ana)
        await cloud.remove("\(duel.id)-host")
        await #expect(throws: DuelServiceError.notFound) { try await service(for: "bia").fetch(code: duel.id) }
    }

    // MARK: Joining

    @Test func `joining starts the duel for both players`() async throws {
        let code = try await service(for: "ana").create(rules: rules, host: ana).id
        let joined = try await service(for: "bia").join(code: code, as: bia)
        #expect(joined.guest == bia)
        #expect(joined.phase == .active)
        #expect(try await service(for: "ana").fetch(code: code) == joined)
    }

    @Test func `only one of many players gets the seat`() async throws {
        let code = try await service(for: "ana").create(rules: rules, host: ana).id
        let outcomes = await withTaskGroup(of: DuelServiceError?.self) { group in
            for index in 0..<20 {
                let service = service(for: "player\(index)")
                group.addTask {
                    do throws(DuelServiceError) {
                        _ = try await service.join(code: code, as: Fighter(name: "P\(index)", look: SlimeLook()))
                        return nil
                    } catch {
                        return error
                    }
                }
            }
            return await group.reduce(into: []) { $0.append($1) }
        }
        #expect(outcomes.count { $0 == nil } == 1)
        #expect(outcomes.count { $0 == .alreadyTaken } == 19)
    }

    @Test func `losing the race between looking and sitting down is reported as taken`() async throws {
        let code = try await service(for: "ana").create(rules: rules, host: ana).id
        let caio = service(for: "caio")
        await cloud.beforeNextSave { _ = try await caio.join(code: code, as: Fighter(name: "Caio", look: SlimeLook())) }
        await #expect(throws: DuelServiceError.alreadyTaken) { try await service(for: "bia").join(code: code, as: bia) }
        #expect(try await service(for: "ana").fetch(code: code).guest?.name == "Caio")
    }

    @Test func `joining again after a lost answer gives back the same seat`() async throws {
        let code = try await service(for: "ana").create(rules: rules, host: ana).id
        await cloud.loseNextAnswer()
        await #expect(throws: DuelServiceError.offline) { try await service(for: "bia").join(code: code, as: bia) }

        // After a crash the app no longer knows which fighter it sent.
        let retried = try await service(for: "bia").join(code: code, as: Fighter(name: "Bia 2", look: SlimeLook()))
        #expect(retried.guest == bia)
    }

    @Test func `the host cannot be their own rival`() async throws {
        let code = try await service(for: "ana").create(rules: rules, host: ana).id
        await #expect(throws: DuelServiceError.cannotJoinOwnDuel) { try await service(for: "ana").join(code: code, as: bia) }
    }

    // MARK: Publishing

    @Test func `publishing never loses hits already on the server`() async throws {
        let code = try await service(for: "ana").create(rules: rules, host: ana).id
        var fighter = ana
        fighter.hits = [hit("b", at: 60), hit("a")]
        try await service(for: "ana").publish(fighter, side: .host, code: code)
        fighter.hits = [hit("c", at: 120)]
        fighter.name = "Aninha"
        try await service(for: "ana").publish(fighter, side: .host, code: code)

        let host = try await service(for: "ana").fetch(code: code).host
        #expect(host.hits.map(\.id) == ["a", "b", "c"])
        #expect(host.name == "Aninha")
    }

    @Test func `a rival's unreadable record does not stop mine from being saved`() async throws {
        let code = try await service(for: "ana").create(rules: rules, host: ana).id
        _ = try await service(for: "bia").join(code: code, as: bia)
        await cloud.overwritePayload(of: "\(code)-guest", with: Data("junk".utf8))
        let saves = await cloud.saveCount
        var hurt = ana
        hurt.merge([hit("1")])
        try await service(for: "ana").publish(hurt, side: .host, code: code)
        #expect(await cloud.saveCount == saves + 1)
    }

    @Test func `a forfeit cannot be taken back`() async throws {
        let code = try await service(for: "ana").create(rules: rules, host: ana).id
        var fighter = ana
        let surrender = Date(timeIntervalSinceReferenceDate: 800_000_000)
        fighter.forfeitedAt = surrender
        try await service(for: "ana").publish(fighter, side: .host, code: code)
        for attempt in [nil, surrender.addingTimeInterval(500)] {
            fighter.forfeitedAt = attempt
            try await service(for: "ana").publish(fighter, side: .host, code: code)
        }
        #expect(try await service(for: "ana").fetch(code: code).host.forfeitedAt == surrender)
    }

    @Test func `a rematch reaches the rival through the duel that ended, until it is taken back`() async throws {
        let code = try await service(for: "ana").create(rules: rules, host: ana).id
        var loser = try await service(for: "bia").join(code: code, as: bia).guest ?? bia
        loser.forfeitedAt = Date(timeIntervalSinceReferenceDate: 800_000_000)
        try await service(for: "bia").publish(loser, side: .guest, code: code)

        let invite = try await service(for: "bia").create(rules: rules, host: bia)
        loser.rematch = invite.id
        try await service(for: "bia").publish(loser, side: .guest, code: code)

        let rival = try await service(for: "ana").fetch(code: code).guest
        #expect(rival?.rematch == invite.id)
        #expect(try await service(for: "ana").fetch(code: invite.id) == invite)
        try await service(for: "bia").cancel(code: invite.id)
        await #expect(throws: DuelServiceError.notFound) { try await service(for: "ana").fetch(code: invite.id) }
    }

    @Test func `two syncs of the same player at once both survive`() async throws {
        let ana = ana, code = try await service(for: "ana").create(rules: rules, host: ana).id
        let background = service(for: "ana")
        var fromBackground = ana, fromApp = ana
        fromBackground.hits = [hit("background")]
        fromApp.hits = [hit("app", at: 60)]
        await cloud.beforeNextSave { [fromBackground] in
            try await background.publish(fromBackground, side: .host, code: code)
        }
        try await service(for: "ana").publish(fromApp, side: .host, code: code)
        #expect(try await background.fetch(code: code).host.hits.map(\.id) == ["background", "app"])
    }

    @Test func `publishing nothing new does not write`() async throws {
        let code = try await service(for: "ana").create(rules: rules, host: ana).id
        var fighter = ana
        fighter.hits = [hit("b", at: 60), hit("a")]
        try await service(for: "ana").publish(fighter, side: .host, code: code)
        let writes = await cloud.saveCount
        try await service(for: "ana").publish(fighter, side: .host, code: code)
        #expect(await cloud.saveCount == writes)
    }

    @Test func `nobody can write for someone else or for an empty seat`() async throws {
        let code = try await service(for: "ana").create(rules: rules, host: ana).id
        await #expect(throws: DuelServiceError.notFound) {
            try await service(for: "bia").publish(bia, side: .guest, code: code)
        }
        await #expect(throws: DuelServiceError.self) {
            try await service(for: "bia").publish(bia, side: .host, code: code)
        }
        #expect(try await service(for: "ana").fetch(code: code).host == ana)
    }

    // MARK: Cancelling

    @Test func `an unanswered invite disappears, and cancelling twice is fine`() async throws {
        let code = try await service(for: "ana").create(rules: rules, host: ana).id
        try await service(for: "ana").cancel(code: code)
        #expect(await cloud.names == ["\(code)-guest"]) // Our own, empty: it keeps everyone else out.
        try await service(for: "ana").cancel(code: code)
        await #expect(throws: DuelServiceError.notFound) { try await service(for: "bia").fetch(code: code) }
        await #expect(throws: DuelServiceError.notFound) { try await service(for: "bia").join(code: code, as: bia) }
    }

    @Test func `a rival who sits down during the cancel keeps the duel`() async throws {
        let code = try await service(for: "ana").create(rules: rules, host: ana).id
        await cloud.beforeNextSave { [bia] in _ = try await service(for: "bia").join(code: code, as: bia) }
        await #expect(throws: DuelServiceError.alreadyTaken) { try await service(for: "ana").cancel(code: code) }
        #expect(try await service(for: "ana").fetch(code: code).phase == .active)
    }

    @Test func `a cancel whose answer got lost still closes the invite`() async throws {
        let code = try await service(for: "ana").create(rules: rules, host: ana).id
        await cloud.loseNextAnswer()
        await #expect(throws: DuelServiceError.offline) { try await service(for: "ana").cancel(code: code) }
        await #expect(throws: DuelServiceError.notFound) { try await service(for: "bia").join(code: code, as: bia) }
        try await service(for: "ana").cancel(code: code)
    }

    @Test func `a duel with a rival cannot be cancelled`() async throws {
        let code = try await service(for: "ana").create(rules: rules, host: ana).id
        _ = try await service(for: "bia").join(code: code, as: bia)
        await #expect(throws: DuelServiceError.alreadyTaken) { try await service(for: "ana").cancel(code: code) }
        #expect(await cloud.names.count == 3)
    }

    // MARK: Trouble

    @Test(arguments: [CKAccountStatus.noAccount, .restricted, .temporarilyUnavailable])
    func `without an iCloud account you can look but not play`(account: CKAccountStatus) async throws {
        let duel = try await service(for: "ana").create(rules: rules, host: ana)
        let signedOut = service(for: "bia", account: account)
        #expect(try await signedOut.fetch(code: duel.id) == duel)
        await #expect(throws: DuelServiceError.notSignedIn) { try await signedOut.create(rules: rules, host: bia) }
        await #expect(throws: DuelServiceError.notSignedIn) { try await signedOut.join(code: duel.id, as: bia) }
        await #expect(throws: DuelServiceError.notSignedIn) { try await signedOut.publish(bia, side: .host, code: duel.id) }
        await #expect(throws: DuelServiceError.notSignedIn) { try await signedOut.cancel(code: duel.id) }
    }

    @Test func `a busy server is retried after the time it asks for`() async throws {
        await cloud.failNextSaves(with: CKError(.requestRateLimited, userInfo: [CKErrorRetryAfterKey: 3.0]), CKError(.zoneBusy))
        let waits = Mutex<[TimeInterval]>([])
        let service = CloudKitDuelService(
            store: Phone(cloud: cloud, user: "ana"), sleep: { wait in waits.withLock { $0.append(wait) } }
        )
        _ = try await service.create(rules: rules, host: ana)
        #expect(waits.withLock { $0 } == [3, 1])
    }

    @Test func `retries are bounded`() async throws {
        let busy = CKError(.serviceUnavailable)
        await cloud.failNextSaves(with: busy, busy, busy, busy)
        await #expect(throws: DuelServiceError.offline) { try await service(for: "ana").create(rules: rules, host: ana) }
        #expect(await cloud.saveCount == 3)
    }

    @Test func `a long wait is left for a later sync`() async throws {
        await cloud.failNextSaves(with: CKError(.requestRateLimited, userInfo: [CKErrorRetryAfterKey: 600.0]))
        await #expect(throws: DuelServiceError.offline) { try await service(for: "ana").create(rules: rules, host: ana) }
        #expect(await cloud.saveCount == 1)
    }

    static let mappings: [(CKError.Code, DuelServiceError)] = [
        (.networkUnavailable, .offline), (.networkFailure, .offline), (.serverResponseLost, .offline),
        (.serviceUnavailable, .offline), (.requestRateLimited, .offline), (.zoneBusy, .offline),
        (.notAuthenticated, .notSignedIn), (.accountTemporarilyUnavailable, .notSignedIn),
        (.managedAccountRestricted, .notSignedIn), (.unknownItem, .notFound),
    ]

    @Test(arguments: mappings)
    func `CloudKit errors become ours, alone or inside a partial failure`(code: CKError.Code, expected: DuelServiceError) {
        #expect(DuelServiceError(CKError(code)) == expected)
        let items: [String: any Error] = ["a": CKError(.batchRequestFailed), "b": CKError(code)]
        #expect(DuelServiceError(CKError(.partialFailure, userInfo: [CKPartialErrorsByItemIDKey: items])) == expected)
    }

    @Test func `unexpected errors stay unknown`() {
        for error in [CKError(.badContainer), CKError(.partialFailure), CancellationError()] as [any Error] {
            guard case .unknown = DuelServiceError(error) else { Issue.record("\(error)"); continue }
        }
        #expect(DuelServiceError(URLError(.notConnectedToInternet)) == .offline)
    }
}
