import DuelCore
import Foundation

extension Match {
    /// A local duel against a bot. Four hits end it, so a whole match fits in a minute.
    static func practice(for profile: Profile) -> Match {
        let color: SlimeColor = switch profile.look.color {
        case .grape, .sky, .mint, .lime: .tangerine
        case .bubblegum, .cherry, .tangerine, .lemon: .mint
        }
        let bot = Fighter(
            name: "Blobby",
            look: SlimeLook(color: color, hat: .sprout, neckwear: .bowtie),
            isTracking: true
        )
        let duel = Duel(
            id: "practice-\(UUID().uuidString)",
            rules: DuelRules(maxHealth: 100, minutesPerHit: 15, damagePerHit: 25),
            createdAt: .now,
            host: profile.fighter(isTracking: true),
            guest: bot
        )
        return Match(duel: duel, side: .host, isPractice: true)
    }
}
