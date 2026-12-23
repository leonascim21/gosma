import DuelCore
import Foundation
import Observation

enum AppSheet: Identifiable, Hashable {
    case setup(DuelRules)
    case join(code: String)
    case editor
    case shortcuts

    var id: Self { self }
}

@Observable
final class AppModel {
    var saved: SavedState {
        didSet { if saved != oldValue { store?.save(saved) } }
    }
    var sheet: AppSheet?

    /// Someone at the door of a chosen app, waiting for the pause screen.
    var knock: SharedStore.Knock?

    /// Why the last sync didn't go through. Nothing is lost: the next one picks up from here.
    var syncFailure: DuelServiceError?
    /// Why this player's minutes aren't being counted, when iOS refused to start.
    var trackingFailure: ScreenTimeError?
    /// The rival's invite to a rematch, while it can still be accepted.
    var rematchOffer: Duel?
    /// True for a moment after opening the app, until the rival's news arrive, so attacks
    /// are acted out in the order they really happened.
    var isCatchingUp = false
    @ObservationIgnored var isSyncing = false
    @ObservationIgnored var needsAnotherSync = false
    @ObservationIgnored private var pendingInvite: String?

    let service: any DuelService
    let screenTime: ScreenTimeController
    private let store: StateStore?

    /// Without a store nothing is written to disk (previews and sample screens).
    init(service: any DuelService, screenTime: ScreenTimeController, store: StateStore?, state: SavedState? = nil) {
        self.service = service
        self.screenTime = screenTime
        self.store = store
        saved = state ?? store?.load() ?? SavedState()
    }

    var profile: Profile? { saved.profile }
    var match: Match? { saved.match }

    // MARK: Profile

    func saveProfile(name: String, look: SlimeLook) {
        var profile = saved.profile ?? Profile(name: name, look: look)
        profile.name = name
        profile.look = look
        saved.profile = profile
        screenTime.share(look)
        if let match, match.result == nil {
            saved.match?.updateMe { $0.name = name; $0.look = look }
            Task { await sync() }
        }
        if let pendingInvite {
            self.pendingInvite = nil
            sheet = .join(code: pendingInvite)
        }
    }

    // MARK: Duels

    func createDuel(rules: DuelRules) async throws(DuelServiceError) {
        guard let profile else { return }
        if let offer = await latestRematchOffer() {
            sheet = .join(code: offer.id)
            return
        }
        let host = profile.fighter()
        let duel = try await service.create(rules: rules, host: host)
        var next = Match(duel: duel, side: .host, published: host)
        if let match, !match.isPractice, match.duel.isOver, let rival = match.rival {
            saved.match?.updateMe { $0.rematch = duel.id }
            next.rematchOf = Match.LastDuel(code: match.duel.id, side: match.side, rivalName: rival.name)
        }
        replaceMatch(with: next)
        Task { await sync() } // Before the player leaves the app, or the rival won't hear about a rematch.
    }

    /// Looks at an invite without accepting it.
    func openInvite(code: String) async throws(DuelServiceError) -> Duel {
        let duel = try await service.fetch(code: code)
        if duel.host.id == profile?.id { throw .cannotJoinOwnDuel }
        // Already in, from an accept whose answer never reached this phone.
        if let guest = duel.guest, guest.id != profile?.id { throw .alreadyTaken }
        // An old link, or a host who gave up on an invite nobody had answered.
        if duel.isOver || duel.host.forfeitedAt != nil { throw .alreadyOver }
        return duel
    }

    func acceptInvite(code: String) async throws(DuelServiceError) {
        guard let profile else { return }
        let guest = profile.fighter()
        let duel = try await service.join(code: code, as: guest)
        replaceMatch(with: Match(duel: duel, side: .guest, published: guest))
        updateTracking() // Both are in: no need to wait for the network.
        Task { await sync() }
    }

    /// - keepingSheet: true when the player is on their way to another invite.
    func cancelInvite(keepingSheet: Bool = false) async throws(DuelServiceError) {
        guard let match, match.rival == nil else { return } // Accepted meanwhile: giving up is another matter.
        do {
            try await service.cancel(code: match.duel.id)
        } catch .notFound {
            // Already gone, which is what was asked for.
        } catch .alreadyTaken {
            await sync() // The rival accepted in the meantime: the duel is on.
            return
        } catch {
            // Offline or signed out. Leave now; whoever still accepts finds a host who gave up.
            saved.match?.updateMe { $0.forfeitedAt = .now }
        }
        replaceMatch(with: nil, keepingSheet: keepingSheet)
    }

    func forfeit() {
        saved.match?.updateMe { $0.forfeitedAt = .now }
        screenTime.stopMonitoring() // Their apps are theirs again, whatever the network does.
        Task { await sync() }
    }

    func leaveMatch() { replaceMatch(with: nil) }

    func markSeen(_ step: BattleReplay.Step) {
        saved.match?.seenHitIDs.formUnion(step.hitIDs)
    }

    private func replaceMatch(with next: Match?, keepingSheet: Bool = false) {
        if let match, !match.isPractice {
            if match.hasUnsentChanges {
                saved.outbox.append(.init(fighter: match.me, side: match.side, code: match.duel.id))
            }
            screenTime.stopMonitoring()
        }
        syncFailure = nil
        trackingFailure = nil
        rematchOffer = nil
        if !keepingSheet { sheet = nil }
        saved.match = next
    }

    // MARK: The pause

    /// Runs when the app comes to the front. Whoever knocked gets an answer before anything else.
    func answerDoor() {
        guard isBusy, screenTime.timer != nil, let knock = screenTime.takeKnock() else { return }
        sheet = nil
        self.knock = knock
    }

    // MARK: Practice

    func startPractice() {
        guard let profile else { return }
        replaceMatch(with: .practice(for: profile))
    }

    /// Pretends someone just spent a hit's worth of minutes in their apps.
    func simulateHit(on side: Side) {
        guard let match, match.isPractice, match.duel.phase == .active else { return }
        let hit = Hit(id: UUID().uuidString, date: .now, damage: match.rules.damagePerHit)
        saved.match?.duel[side]?.merge([hit])
    }

    // MARK: Links

    func open(_ link: URL) {
        guard let code = InviteCode.code(from: link) else { return }
        guard profile != nil else {
            pendingInvite = code
            return
        }
        sheet = .join(code: code)
    }

    /// A real duel in progress. Accepting another invite would abandon it.
    var isBusy: Bool {
        guard let match else { return false }
        return !match.isPractice && match.result == nil
    }

    /// Something is still to be heard or to be sent. A last word can outlive its duel.
    var needsBackgroundSync: Bool {
        isBusy || match?.hasUnsentChanges == true || !saved.outbox.isEmpty
    }
}
