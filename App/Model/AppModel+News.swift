import DuelCore
import UserNotifications

/// Tells the player what the rival did while Gosma was closed.
extension AppModel {
    /// Only one at a time, so newer news replaces older.
    private static let newsID = "rival"

    /// Posts at most one notification about what changed since `before`. Without permission it does nothing.
    func announceNews(since before: Match?) {
        guard let before, let match, !match.isPractice, let rival = match.rival,
              let news = RivalNews(for: match.side, from: before.duel, to: match.duel)
        else { return }
        let content = UNMutableNotificationContent()
        let sound: Sound
        switch news {
        case .accepted:
            sound = .start
            content.title = "\(rival.name) accepted your duel"
            content.body = match.me.isTracking
                ? "It’s on. Your apps are blocked until you ask to go in."
                : "Open Gosma so your minutes start counting."
        case .gotHit:
            sound = .splat
            content.title = "\(rival.name)’s slime got hit"
            content.body = "Come watch yours land on it."
        }
        // Without any sound the phone wouldn't buzz either. Whether it may is up to iOS Settings.
        content.sound = Preferences.isSoundOn ? UNNotificationSound(named: .init("\(sound.files[0]).wav")) : .default
        UNUserNotificationCenter.current().add(UNNotificationRequest(identifier: Self.newsID, content: content, trigger: nil))
    }

    /// Whoever opens the app sees it all there.
    func clearNews() {
        UNUserNotificationCenter.current().removeDeliveredNotifications(withIdentifiers: [Self.newsID])
    }
}
