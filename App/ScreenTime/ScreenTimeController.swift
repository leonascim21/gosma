import Combine
import DeviceActivity
import DuelCore
import FamilyControls
import Foundation
import Observation
import OSLog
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
        didSet { defaults.set(try? JSONEncoder().encode(selection), forKey: Self.selectionKey) }
    }
    var selectionCount: Int {
        selection.applicationTokens.count + selection.categoryTokens.count + selection.webDomainTokens.count
    }

    private static let selectionKey = "selection"
    private static let approvedKey = "screenTimeApproved"

    @ObservationIgnored private let store = SharedStore.appGroupStore()
    @ObservationIgnored private let defaults = UserDefaults(suiteName: SharedStore.appGroup) ?? .standard
    @ObservationIgnored private let activities = DeviceActivityCenter()
    @ObservationIgnored private var statusUpdates: AnyCancellable?
    @ObservationIgnored private var pendingRequest: Task<Bool, Never>?
    @ObservationIgnored private var sawApproval = false
    @ObservationIgnored private let log = Logger(subsystem: "com.leonascim.gosma", category: "ScreenTime")

    init() {
        selection = defaults.data(forKey: Self.selectionKey)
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

    /// Asks to show alerts when the slime takes damage. Returns whether they are allowed.
    func requestNotifications() async -> Bool {
        (try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound])) ?? false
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

    // MARK: Monitoring

    /// True while iOS is watching for this duel and access is still granted.
    func isMonitoring(duelID: String) -> Bool {
        guard access == .approved, let config = store?.loadConfig(), config.duelID == duelID else { return false }
        return activities.activities.contains(DeviceActivityName(config.sessionID))
    }

    /// Starts watching. Does nothing if this duel is already being watched, because a restart zeroes iOS's count.
    /// Throws `ScreenTimeError`.
    func startMonitoring(duelID: String, rules: DuelRules) throws {
        guard access == .approved else { throw ScreenTimeError.permissionNeeded }
        guard !isMonitoring(duelID: duelID) else { return }
        // An event without tokens would count every app on the phone.
        guard selectionCount > 0 else { throw ScreenTimeError.nothingSelected }
        guard let store else { throw ScreenTimeError.unavailable }

        let previous = store.loadConfig()
        let config = MonitorConfig(duelID: duelID, startedAt: .now, rules: rules)
        let activity = DeviceActivityName(config.sessionID)
        do {
            // The extension can be called the moment monitoring starts, so its config must be there first.
            try store.saveConfig(config)
            try activities.startMonitoring(activity, during: Self.everyDay, events: events(for: config))
        } catch {
            log.error("Monitoring failed to start: \(error)")
            if let previous { try? store.saveConfig(previous) } else { store.clearConfig() }
            let failure = ScreenTimeError(monitoring: error)
            if failure == .permissionNeeded { remember(.notDetermined) }
            throw failure
        }
        activities.stopMonitoring(activities.activities.filter { $0 != activity })
    }

    func stopMonitoring() {
        activities.stopMonitoring()
        store?.clearConfig()
    }

    /// Hits the extension recorded for this duel.
    func recordedHits(duelID: String) -> [Hit] { store?.hits(duelID: duelID) ?? [] }

    private static let everyDay = DeviceActivitySchedule(
        intervalStart: DateComponents(hour: 0, minute: 0),
        intervalEnd: DateComponents(hour: 23, minute: 59),
        repeats: true
    )

    /// Contract with DuelMonitor: the activity is named after the session, each event after its mark's index.
    private func events(for config: MonitorConfig) -> [DeviceActivityEvent.Name: DeviceActivityEvent] {
        let events = config.dailyThresholds.map { index in
            let minutes = index * config.rules.minutesPerHit
            return (
                DeviceActivityEvent.Name(String(index)),
                DeviceActivityEvent(
                    applications: selection.applicationTokens,
                    categories: selection.categoryTokens,
                    webDomains: selection.webDomainTokens,
                    threshold: DateComponents(hour: minutes / 60, minute: minutes % 60),
                    includesPastActivity: false // Minutes spent before the duel are free.
                )
            )
        }
        return Dictionary(uniqueKeysWithValues: events)
    }
}
