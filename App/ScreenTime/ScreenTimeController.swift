import Combine
import DuelCore
import FamilyControls
import Foundation
import Observation
import OSLog
import SlimeKit
import SwiftUI
import UserNotifications

/// Everything the UI needs from Screen Time.
@Observable
final class ScreenTimeController {
    enum Access { case notDetermined, denied, approved }

    private(set) var access: Access
    /// Why the last `requestAccess()` failed, with text ready to show.
    private(set) var accessError: ScreenTimeError?
    /// The apps that cost health. Tokens are opaque and only valid on this phone.
    /// Changing it doesn't affect a duel already being watched.
    var selection: FamilyActivitySelection {
        didSet { defaults.set(try? JSONEncoder().encode(selection), forKey: Gate.selectionKey) }
    }
    var selectionCount: Int {
        selection.applicationTokens.count + selection.categoryTokens.count + selection.webDomainTokens.count
    }

    /// Why the chosen apps can't be used for a duel, if they can't.
    var selectionProblem: ScreenTimeError? {
        // An event without tokens would count every app on the phone.
        if selectionCount == 0 { return .nothingSelected }
        let counts = [selection.applicationTokens.count, selection.categoryTokens.count, selection.webDomainTokens.count]
        return counts.contains { $0 > Gate.mostTokens } ? .tooManySelected : nil
    }

    private static let approvedKey = "screenTimeApproved"

    /// The countdown to this player's next hit, as of the last look. Nil when no duel is being counted.
    private(set) var timer: DamageTimer?

    @ObservationIgnored private let gate: Gate?
    @ObservationIgnored private let defaults = UserDefaults(suiteName: SharedStore.appGroup) ?? .standard
    @ObservationIgnored private var statusUpdates: AnyCancellable?
    @ObservationIgnored private var pendingRequest: Task<Bool, Never>?
    @ObservationIgnored private var sawApproval = false
    @ObservationIgnored private let log = Logger(subsystem: "com.leonascim.gosma", category: "ScreenTime")

    init(gate: Gate? = Gate()) {
        self.gate = gate
        timer = gate?.store.timer()
        selection = defaults.data(forKey: Gate.selectionKey)
            .flatMap { try? JSONDecoder().decode(FamilyActivitySelection.self, from: $0) } ?? FamilyActivitySelection()
        // iOS reports "not determined" on every launch until it has checked, so trust the last answer meanwhile.
        access = defaults.bool(forKey: Self.approvedKey) ? .approved : .notDetermined
        statusUpdates = AuthorizationCenter.shared.$authorizationStatus
            .receive(on: DispatchQueue.main)
            .sink { [weak self] in self?.update(to: $0) }
        if access == .approved {
            Task { await confirmAccess() }
        }
    }

    // MARK: Permission

    /// Shows Apple's permission sheet if needed. Returns whether access was granted.
    func requestAccess() async -> Bool {
        // iOS answers a second request during the first with "another app is in control".
        if let pendingRequest { return await pendingRequest.value }
        let request = Task { await askForAccess() }
        pendingRequest = request
        defer { pendingRequest = nil }
        return await request.value
    }

    private func askForAccess() async -> Bool {
        accessError = nil
        do {
            try await AuthorizationCenter.shared.requestAuthorization(for: .individual)
            remember(.approved)
        } catch {
            log.error("Screen Time permission failed: \(error)")
            accessError = ScreenTimeError(authorization: error)
            remember(AuthorizationCenter.shared.authorizationStatus == .denied ? .denied : .notDetermined)
        }
        return access == .approved
    }

    /// Asks to show alerts about the duel. Returns whether they are allowed.
    func requestNotifications() async -> Bool {
        (try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound])) ?? false
    }

    /// False once the player said yes or no: iOS only asks once.
    func canAskForNotifications() async -> Bool {
        await UNUserNotificationCenter.current().notificationSettings().authorizationStatus == .notDetermined
    }

    private func update(to status: AuthorizationStatus) {
        switch status {
        case .notDetermined:
            // Before iOS has checked it means nothing; after an approval it means access was taken away.
            if sawApproval { remember(.notDetermined) }
        case .denied:
            remember(.denied)
        default: // iOS 26.4 adds a second kind of approval.
            sawApproval = true
            remember(.approved)
        }
    }

    /// Apple documents that the status is only filled in by a request. When access still stands
    /// the request is silent; when it was revoked in Settings, the duel needs it back anyway.
    private func confirmAccess() async {
        try? await Task.sleep(for: .seconds(1))
        guard access == .approved, AuthorizationCenter.shared.authorizationStatus == .notDetermined else { return }
        _ = await requestAccess()
    }

    private func remember(_ access: Access) {
        self.access = access
        defaults.set(access == .approved, forKey: Self.approvedKey)
    }

    // MARK: The duel

    /// True while the chosen apps are blocked or counted for this duel and access is still granted.
    func isMonitoring(duelID: String) -> Bool {
        access == .approved && selectionProblem == nil && gate?.store.timer()?.duelID == duelID
    }

    /// Blocks the chosen apps until the player asks to be let in. Calling it again only puts things back in order.
    /// Throws `ScreenTimeError`.
    func startMonitoring(duelID: String, rules: DuelRules) throws {
        guard access == .approved else { throw ScreenTimeError.permissionNeeded }
        if let selectionProblem { throw selectionProblem }
        guard let gate else { throw ScreenTimeError.unavailable }
        do { try gate.begin(duelID: duelID, rules: rules) } catch { throw ScreenTimeError.couldNotStart }
        timer = gate.store.timer()
    }

    func stopMonitoring() {
        gate?.end()
        timer = nil
        Task { await Countdown.end() }
    }

    /// Catches up with what happened outside the app.
    func refresh() async {
        guard let gate else { return }
        gate.settle(isApp: true)
        timer = gate.store.timer()
        if let timer, timer.pass != nil {
            // It runs by the clock while we're away, minutes outside the apps included.
            await Countdown.run(for: timer, look: gate.store.look, isCorrection: true)
        } else {
            await Countdown.end()
        }
    }

    /// Hits the extension recorded for this duel.
    func recordedHits(duelID: String) -> [Hit] { gate?.store.hits(duelID: duelID) ?? [] }

    // MARK: Going in and out

    /// Someone asked to be let in, on the block screen or through Shortcuts, just now.
    func takeKnock() -> SharedStore.Knock? { gate?.store.takeKnock() }

    /// Opens the chosen apps and starts the countdown. Throws `ScreenTimeError`.
    func letIn(look: SlimeLook) async throws {
        if let gate {
            do {
                try gate.letIn()
            } catch {
                log.error("Couldn't start counting: \(error)")
                throw ScreenTimeError(monitoring: error)
            }
            timer = gate.store.timer()
        } else {
            timer?.openPass(at: .now) // Sample screens.
        }
        if let timer { await Countdown.run(for: timer, look: look) }
    }

    /// - wentIn: false if the player turned around at the door.
    func leave(wentIn: Bool = true) async {
        gate?.leave(wentIn: wentIn)
        timer?.leave(at: .now, wentIn: wentIn)
        await Countdown.end()
    }

    /// Lets the block screen and the countdown show this slime.
    func share(_ look: SlimeLook) {
        guard let store = gate?.store else { return }
        try? store.save(look)
        let renderer = ImageRenderer(content: SlimePortrait(look: look, mood: .worried).frame(width: 180, height: 190))
        renderer.scale = 2
        if let picture = renderer.uiImage?.pngData() { try? store.saveFile(picture, as: SharedStore.portraitFile) }
    }

    func hasRun(_ automation: Automation) -> Bool { gate.flatMap { automation.lastRun(in: $0.store) } != nil }
}

#if DEBUG
extension ScreenTimeController {
    static func sample(_ timer: DamageTimer) -> ScreenTimeController {
        let controller = ScreenTimeController(gate: nil)
        controller.timer = timer
        return controller
    }
}
#endif
