import DuelCore
import ManagedSettings
import ManagedSettingsUI
import UIKit

/// What iOS shows over a chosen app. The layout is Apple's; the slime and the words are ours.
final class BlockScreen: ShieldConfigurationDataSource {
    override func configuration(shielding application: Application) -> ShieldConfiguration { screen }
    override func configuration(shielding application: Application, in category: ActivityCategory) -> ShieldConfiguration { screen }
    override func configuration(shielding webDomain: WebDomain) -> ShieldConfiguration { screen }
    override func configuration(shielding webDomain: WebDomain, in category: ActivityCategory) -> ShieldConfiguration { screen }

    private var screen: ShieldConfiguration {
        let ink = UIColor(red: 0.090, green: 0.086, blue: 0.110, alpha: 1)
        let inkSoft = UIColor(red: 0.40, green: 0.39, blue: 0.43, alpha: 1)
        let store = SharedStore.appGroupStore()
        let words = BlockWords(store: store, now: .now)
        return ShieldConfiguration(
            backgroundColor: .white,
            icon: store?.file(SharedStore.portraitFile).flatMap(UIImage.init(data:)),
            title: .init(text: words.title, color: ink),
            subtitle: .init(text: words.subtitle, color: inkSoft),
            primaryButtonLabel: .init(text: "Never mind", color: .white),
            primaryButtonBackgroundColor: ink,
            secondaryButtonLabel: .init(text: "Open anyway", color: ink)
        )
    }
}

private struct BlockWords {
    var title = "Still want in?"
    var subtitle = "Open Gosma to decide."

    init(store: SharedStore?, now: Date) {
        guard let store, let timer = store.timer() else { return }
        let left = timer.minutesLeft(at: now)
        let damage = timer.rules.damagePerHit
        let hits = store.hits(duelID: timer.duelID)
        let isLastHit = timer.rules.maxHealth - hits.reduce(0) { $0 + $1.damage } <= damage
        if let last = hits.map(\.date).max(), abs(now.timeIntervalSince(last)) < 120 {
            title = "Splat! −\(damage) health"
            subtitle = "Your slime just got hit. Another \(left) min \(isLastHit ? "would finish it" : "costs \(damage) more")."
        } else if let refill = timer.refillsAt(from: now) {
            let time = refill.roundedUpToMinute.formatted(Date.FormatStyle(date: .omitted, time: .shortened))
            subtitle = "\(left) min in here \(isLastHit ? "would finish your slime" : "until your next hit"). Stay out until \(time) and the timer is full again."
        } else {
            subtitle = "\(left) min in here \(isLastHit ? "would finish your slime" : "costs \(damage) health")."
        }
        // Before iOS 26.5 this screen can't open Gosma by itself.
        if #unavailable(iOS 26.5) { subtitle += "\n\nTo go in, tap Open anyway, then open Gosma." }
    }
}
