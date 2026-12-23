import DeviceActivity
import DuelCore
import Foundation
import UserNotifications

/// Runs outside the app, woken by iOS at each minute of use, with about 6 MB of memory to spare.
final class DuelMonitor: DeviceActivityMonitor {
    override func eventDidReachThreshold(_ event: DeviceActivityEvent.Name, activity: DeviceActivityName) {
        super.eventDidReachThreshold(event, activity: activity)
        guard let gate = Gate(), let mark = Int(event.rawValue), let passID = Gate.passID(counting: activity),
              let (reaction, timer) = gate.reach(mark, passID: passID), case .hit(let hit) = reaction
        else { return }

        let left = timer.rules.maxHealth - gate.store.hits(duelID: timer.duelID).reduce(0) { $0 + $1.damage }
        // Nothing left to protect. The app closes the books when it opens.
        if left <= 0 { gate.end() }
        announce(hit, healthLeft: left, duelID: timer.duelID)
    }

    /// Time to see whether the player is still in there.
    override func intervalDidEnd(for activity: DeviceActivityName) {
        super.intervalDidEnd(for: activity)
        // The other kind ends every night at 23:59, in the middle of whatever is going on.
        if Gate.passID(counting: activity) == nil { Gate()?.settle() }
    }

    private func announce(_ hit: Hit, healthLeft left: Int, duelID: String) {
        let content = UNMutableNotificationContent()
        if left > 0 {
            content.title = "Splat! Your slime got hit"
            content.body = "You lost \(hit.damage) health and have \(left) left. Come see the damage."
        } else {
            content.title = "Your slime is a puddle"
            content.body = "You’re out of health. Come see the final hit."
        }
        if Preferences.isSoundOn { content.sound = .default }
        // One notification per duel: a new hit replaces the old news.
        UNUserNotificationCenter.current().add(UNNotificationRequest(identifier: duelID, content: content, trigger: nil))
    }
}
