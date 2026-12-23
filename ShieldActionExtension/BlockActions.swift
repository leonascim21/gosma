import DuelCore
import Foundation
import ManagedSettings
import UserNotifications

/// The two buttons of the block screen.
final class BlockActions: ShieldActionDelegate {
    override func handle(
        action: ShieldAction, for application: ApplicationToken,
        completionHandler: @escaping (ShieldActionResponse) -> Void
    ) {
        answer(action, app: try? JSONEncoder().encode(application), completionHandler)
    }

    override func handle(
        action: ShieldAction, for webDomain: WebDomainToken,
        completionHandler: @escaping (ShieldActionResponse) -> Void
    ) {
        answer(action, completionHandler)
    }

    override func handle(
        action: ShieldAction, for category: ActivityCategoryToken,
        completionHandler: @escaping (ShieldActionResponse) -> Void
    ) {
        answer(action, completionHandler)
    }

    private func answer(_ action: ShieldAction, app: Data? = nil, _ respond: @escaping (ShieldActionResponse) -> Void) {
        guard action == .secondaryButtonPressed else { return respond(.close) }
        try? SharedStore.appGroupStore()?.leaveKnock(.init(app: app))
        if #available(iOS 26.5, *) { return respond(.openParentalControlsApp) }

        let content = UNMutableNotificationContent()
        content.title = "Still want in?"
        content.body = "Tap to open Gosma and decide."
        // Answer only once it's on its way: iOS stops this extension right after.
        nonisolated(unsafe) let respond = respond
        UNUserNotificationCenter.current().add(UNNotificationRequest(identifier: "knock", content: content, trigger: nil)) { _ in
            respond(.close)
        }
    }
}
