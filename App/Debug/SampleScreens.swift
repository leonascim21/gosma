#if DEBUG
import DuelCore
import Foundation

/// `-screen <name>` opens straight at a screen with sample data. Nothing is saved.
/// Names: onboarding, home, setup, waiting, join, invite, practice, arena, arena-hit, knockout, result, loss, loss-open, editor,
/// pause, pause-hit, timer, shortcuts.
/// `live` is the exception: a duel against nobody that really blocks and counts the apps chosen on this device,
/// with a hit every 2 minutes. Opening the app without arguments ends it.
/// `-rivalJoins YES` with `waiting` makes the rival accept a few seconds later.
extension AppModel {
    static func sampleFromArguments() -> AppModel? {
        guard let screen = UserDefaults.standard.string(forKey: "screen") else { return nil }
        let me = Profile(name: "Leo", look: SlimeLook(color: .grape, hat: .crown))
        let rules = DuelRules()
        let service = SampleDuelService(
            duel: Duel(id: "GSM23456", rules: rules, createdAt: .now - 26 * 3600, host: .mia),
            rivalJoins: UserDefaults.standard.bool(forKey: "rivalJoins")
        )

        /// A timer with `used` minutes on it, left `ago` minutes ago.
        func timer(used: Int, ago: Double) -> DamageTimer {
            var timer = DamageTimer(duelID: "GSM23456", rules: rules)
            let left = Date.now - ago * 60, start = left - Double(used) * 60
            let pass = timer.openPass(at: start)
            for mark in 0..<used { _ = timer.reach(mark + 1, passID: pass.id, at: start + Double(mark + 1) * 60) }
            timer.leave(at: left)
            return timer
        }

        func model(_ match: Match? = nil, sheet: AppSheet? = nil, timer: DamageTimer? = nil) -> AppModel {
            let model = AppModel(
                service: service, screenTime: timer.map(ScreenTimeController.sample) ?? ScreenTimeController(), store: nil,
                state: SavedState(profile: me, match: match)
            )
            model.sheet = sheet
            return model
        }

        func duel(mine: Int, theirs: Int, unseen: Set<String> = []) -> Match {
            var host = me.fighter(isTracking: true)
            host.hits = .sample("leo", count: mine, damage: rules.damagePerHit, hoursAgo: 1.4)
            var guest = Fighter.mia
            guest.hits = .sample("mia", count: theirs, damage: rules.damagePerHit, hoursAgo: 0.4)
            let duel = Duel(id: "GSM23456", rules: rules, createdAt: .now - 26 * 3600, host: host, guest: guest)
            let seen = Set((host.hits + guest.hits).map(\.id)).subtracting(unseen)
            return Match(duel: duel, side: .host, seenHitIDs: seen, published: host)
        }

        switch screen {
        case "onboarding":
            return AppModel(service: service, screenTime: ScreenTimeController(), store: nil, state: SavedState())
        case "home": return model()
        case "setup": return model(sheet: .setup(rules))
        case "waiting":
            let host = me.fighter()
            return model(Match(
                duel: Duel(id: "GSM23456", rules: rules, createdAt: .now, host: host),
                side: .host, published: host
            ))
        case "join": return model(sheet: .join(code: ""))
        case "invite": return model(sheet: .join(code: "GSM23456"))
        case "practice": return model(.practice(for: me))
        case "arena": return model(duel(mine: 3, theirs: 5))
        case "arena-hit": return model(duel(mine: 3, theirs: 5, unseen: ["leo-1", "mia-1"]))
        case "knockout": return model(duel(mine: 6, theirs: 10, unseen: ["mia-1"]))
        case "result": return model(duel(mine: 6, theirs: 10))
        case "loss": return model(duel(mine: 10, theirs: 6))
        case "loss-open":
            // Mia's phone hasn't said it is done counting, so the result could still turn around.
            return model(duel(mine: 10, theirs: 9))
        case "pause", "pause-hit":
            let model = model(duel(mine: 3, theirs: 5), timer: timer(used: screen == "pause" ? 14 : 0, ago: 6))
            model.knock = .init()
            return model
        case "live":
            let duel = Duel(
                id: InviteCode.random(), rules: DuelRules(minutesPerHit: 2, cooldownMinutes: 15), createdAt: .now,
                host: me.fighter(), guest: .mia
            )
            return AppModel(
                service: SampleDuelService(duel: duel, rivalJoins: false), screenTime: ScreenTimeController(), store: nil,
                state: SavedState(profile: me, match: Match(duel: duel, side: .host, published: duel.host))
            )
        case "timer": return model(duel(mine: 3, theirs: 5), timer: timer(used: 14, ago: 6))
        case "shortcuts": return model(duel(mine: 3, theirs: 5), sheet: .shortcuts)
        case "editor": return model(sheet: .editor)
        default: return nil
        }
    }
}

private extension Fighter {
    nonisolated static var mia: Fighter {
        Fighter(
            id: UUID(uuidString: "A0A0A0A0-0000-4000-8000-000000000001")!,
            name: "Mia", look: SlimeLook(color: .tangerine, hat: .bow), isTracking: true
        )
    }
}

private extension [Hit] {
    /// Numbered from the most recent, `owner-1`, back in time.
    static func sample(_ owner: String, count: Int, damage: Int, hoursAgo: Double) -> [Hit] {
        (1...count).map { index in
            Hit(id: "\(owner)-\(index)", date: .now - (hoursAgo + Double(index - 1) * 1.7) * 3600, damage: damage)
        }
    }
}

/// An in-memory stand-in for iCloud, so the online flow can be walked through on a simulator.
private actor SampleDuelService: DuelService {
    private var duels: [String: Duel] = [:]
    private var fetches = 0
    private let rivalJoins: Bool

    init(duel: Duel, rivalJoins: Bool) {
        duels[duel.id] = duel
        self.rivalJoins = rivalJoins
    }

    func create(rules: DuelRules, host: Fighter) async throws(DuelServiceError) -> Duel {
        let duel = Duel(id: InviteCode.random(), rules: rules, createdAt: .now, host: host)
        duels[duel.id] = duel
        return duel
    }

    func fetch(code: String) async throws(DuelServiceError) -> Duel {
        try? await Task.sleep(for: .milliseconds(300))
        guard var duel = duels[code] else { throw .notFound }
        fetches += 1
        if rivalJoins, fetches > 1, duel.guest == nil {
            duel.guest = .mia
            duels[code] = duel
        }
        return duel
    }

    func join(code: String, as guest: Fighter) async throws(DuelServiceError) -> Duel {
        guard duels[code] != nil else { throw .notFound }
        guard duels[code]?.guest == nil else { throw .alreadyTaken }
        duels[code]?.guest = guest
        return duels[code]!
    }

    /// The sample duels start on the phone, so publishing also puts them here.
    func publish(_ fighter: Fighter, side: Side, code: String) async throws(DuelServiceError) {
        duels[code]?[side] = fighter
    }

    func cancel(code: String) async throws(DuelServiceError) {
        duels[code] = nil
    }
}
#endif
