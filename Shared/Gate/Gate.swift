import DeviceActivity
import DuelCore
import FamilyControls
import Foundation
import ManagedSettings

/// Blocks the chosen apps, lets the player in for a while, and has iOS count the minutes.
/// Used by the app and by the monitor extension, whichever is awake; `SharedStore` is the memory they share.
nonisolated struct Gate {
    static let selectionKey = "selection"
    /// More tokens than this in one kind, and iOS may block nothing at all.
    static let mostTokens = 50

    let store: SharedStore
    private let shield = ManagedSettingsStore(named: .init("duel"))
    private let center = DeviceActivityCenter()

    /// Nil when the App Group entitlement is missing.
    init?() {
        guard let store = SharedStore.appGroupStore() else { return nil }
        self.store = store
    }

    var selection: FamilyActivitySelection {
        UserDefaults(suiteName: SharedStore.appGroup)?.data(forKey: Self.selectionKey)
            .flatMap { try? JSONDecoder().decode(FamilyActivitySelection.self, from: $0) } ?? FamilyActivitySelection()
    }

    // MARK: The block

    func block() {
        let selection = selection
        // Nil, not empty: an empty set still counts as a setting.
        func some<T>(_ tokens: Set<T>) -> Set<T>? { tokens.isEmpty ? nil : tokens }
        shield.shield.applications = some(selection.applicationTokens)
        shield.shield.applicationCategories = some(selection.categoryTokens).map { .specific($0) }
        shield.shield.webDomains = some(selection.webDomainTokens)
        shield.shield.webDomainCategories = some(selection.categoryTokens).map { .specific($0) }
    }

    func unblock() { shield.clearAllSettings() }

    // MARK: A duel

    func begin(duelID: String, rules: DuelRules) throws {
        if store.timer()?.duelID != duelID { try store.save(DamageTimer(duelID: duelID, rules: rules)) }
        settle(isApp: true)
    }

    func end() {
        store.clearTimer()
        _ = store.takeKnock()
        center.stopMonitoring()
        unblock()
    }

    // MARK: Going in and out

    /// Opens the apps once iOS is counting, never before.
    func letIn(at now: Date = .now) throws {
        guard let before = store.timer(), let pass = try store.updateTimer({ $0.openPass(at: now) }) else { return }
        do {
            try count(pass)
        } catch {
            _ = try? store.updateTimer { $0 = before }
            throw error
        }
        unblock()
    }

    /// The player says they are done, or turns around at the door.
    func leave(at now: Date = .now, wentIn: Bool = true) {
        _ = try? store.updateTimer { $0.leave(at: now, wentIn: wentIn) }
        close()
    }

    /// A Shortcuts automation says a chosen app was opened. Returns whether the player has to confirm.
    func stepIn(at now: Date = .now) -> Bool {
        guard let mustAsk = try? store.updateTimer({ $0.stepIn(at: now) }) else { return false }
        if mustAsk { close() }
        return mustAsk
    }

    /// And that it was closed.
    func stepOut(at now: Date = .now) {
        _ = try? store.updateTimer { $0.stepOut(at: now) }
    }

    private func close() {
        if store.timer() != nil { block() }
        // Read again: another process may have let the player in, or ended the duel, in the meantime.
        // Without a duel nothing may stay blocked. "I'm out" can outlive the duel it was for.
        let timer = store.timer()
        if timer?.pass == nil { center.stopMonitoring() }
        if timer == nil || timer?.pass != nil { unblock() }
    }

    // MARK: Counting

    /// iOS counted another minute.
    func reach(_ mark: Int, passID: String, at now: Date = .now) -> (reaction: DamageTimer.Reaction, timer: DamageTimer)? {
        guard let result = try? store.reach(mark, passID: passID, at: now) else { return nil }
        switch result.reaction {
        case .ignored, .counted:
            break
        case .expired, .hit:
            close()
        case .falseMark:
            if let fresh = try? store.updateTimer({ $0.restartPass(at: now) }) ?? nil {
                do { try count(fresh) } catch { leave(at: now) }
            }
        }
        return result
    }

    /// Puts the phone in the state the timer says it should be in. Safe to call at any time.
    /// - isApp: only the app also repairs a pass that iOS isn't counting. An extension could catch the app halfway through `letIn`.
    func settle(at now: Date = .now, isApp: Bool = false) {
        guard store.timer() != nil else {
            center.stopMonitoring()
            return unblock()
        }
        guard let check = try? store.updateTimer({ $0.check(at: now) }) else { return }
        switch check {
        case .later(let date):
            guard let pass = store.timer()?.pass else { return }
            do { try wake(at: date, for: pass) } catch { leave(at: now) }
        case .expired:
            close()
        case .nothing:
            guard let pass = store.timer()?.pass else { return close() }
            if isApp, !center.activities.contains(Self.counting(pass.id)) { leave(at: now) }
        }
    }

    // MARK: What we ask of iOS

    private static func counting(_ passID: String) -> DeviceActivityName { .init("pass-\(passID)") }
    private static func check(_ passID: String) -> DeviceActivityName { .init("check-\(passID)") }

    /// The pass an activity was started for. Nil for checks.
    static func passID(counting activity: DeviceActivityName) -> String? {
        activity.rawValue.hasPrefix("pass-") ? String(activity.rawValue.dropFirst(5)) : nil
    }

    /// A callback for every minute of use, each named after its number.
    private func count(_ pass: DamageTimer.Pass) throws {
        let selection = selection
        let events = (1...pass.minutesToHit).map { mark in
            let seconds = mark * 60 - Int(pass.carried)
            return (
                DeviceActivityEvent.Name(String(mark)),
                DeviceActivityEvent(
                    applications: selection.applicationTokens,
                    categories: selection.categoryTokens,
                    webDomains: selection.webDomainTokens,
                    threshold: DateComponents(hour: seconds / 3600, minute: seconds / 60 % 60, second: seconds % 60),
                    includesPastActivity: false
                )
            )
        }
        let everyDay = DeviceActivitySchedule(
            intervalStart: DateComponents(hour: 0, minute: 0),
            intervalEnd: DateComponents(hour: 23, minute: 59),
            repeats: true
        )
        try center.startMonitoring(Self.counting(pass.id), during: everyDay, events: Dictionary(uniqueKeysWithValues: events))
        try wake(at: pass.nextCheck, for: pass)
        let current = [Self.counting(pass.id), Self.check(pass.id)]
        let old = center.activities.filter { !current.contains($0) }
        // An empty list would stop everything, the pass included.
        if !old.isEmpty { center.stopMonitoring(old) }
    }

    /// Has iOS call the monitor extension at `date`. iOS refuses intervals under 15 minutes, so this
    /// one starts in the past and only its end matters.
    private func wake(at date: Date, for pass: DamageTimer.Pass) throws {
        let parts: Set<Calendar.Component> = [.year, .month, .day, .hour, .minute, .second]
        try center.startMonitoring(Self.check(pass.id), during: DeviceActivitySchedule(
            intervalStart: Calendar.current.dateComponents(parts, from: date - 16 * 60),
            intervalEnd: Calendar.current.dateComponents(parts, from: date),
            repeats: false
        ))
    }
}
