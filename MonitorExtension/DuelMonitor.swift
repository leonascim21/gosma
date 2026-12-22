import DeviceActivity
import DuelCore
import Foundation
import UserNotifications

/// Runs outside the app, woken by iOS at each usage mark, with about 6 MB of memory to spare.
final class DuelMonitor: DeviceActivityMonitor {
    override func eventDidReachThreshold(_ event: DeviceActivityEvent.Name, activity: DeviceActivityName) {
        super.eventDidReachThreshold(event, activity: activity)
        // Contract with ScreenTimeController: the event is named after its mark's index, the activity after the session.
        guard let index = Int(event.rawValue),
              let store = SharedStore.appGroupStore(),
              let config = store.loadConfig(), config.sessionID == activity.rawValue,
              let newHits = try? store.recordHits(reaching: index)
        else { return }
        guard !newHits.isEmpty else {
            if store.isFalseMark(index) { startOver(activity, config: config, store: store) }
            return
        }

        let lost = newHits.reduce(0) { $0 + $1.damage }
        let left = config.rules.maxHealth - store.hits(duelID: config.duelID).reduce(0) { $0 + $1.damage }
        let content = UNMutableNotificationContent()
        if left > 0 {
            content.title = "Splat! Your slime got hit"
            content.body = "You lost \(lost) health and have \(left) left. Come see the damage."
        } else {
            content.title = "Your slime is a puddle"
            content.body = "You’re out of health. Come see the final hit."
        }
        content.sound = .default
        // One notification per duel: a new hit replaces the old news.
        UNUserNotificationCenter.current().add(UNNotificationRequest(identifier: config.duelID, content: content, trigger: nil))
    }

    /// Same apps, same marks, counting from zero. Later callbacks of the old session are ignored.
    private func startOver(_ activity: DeviceActivityName, config: MonitorConfig, store: SharedStore) {
        let center = DeviceActivityCenter()
        guard let fresh = config.recovered(at: .now), let schedule = center.schedule(for: activity) else { return }
        do {
            try store.saveConfig(fresh)
            try center.startMonitoring(DeviceActivityName(fresh.sessionID), during: schedule, events: center.events(for: activity))
            center.stopMonitoring([activity])
        } catch {
            try? store.saveConfig(config)
        }
    }
}
