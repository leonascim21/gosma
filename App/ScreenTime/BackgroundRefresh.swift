import BackgroundTasks

/// Lets iOS wake the app now and then to sync the duel. Each request is good for one run, so schedule
/// again when entering the background and inside the task itself.
///
/// The scene must have `.backgroundTask(.appRefresh(BackgroundRefresh.identifier))`: without it,
/// `schedule()` crashes the app instead of throwing.
nonisolated enum BackgroundRefresh {
    /// Also listed under BGTaskSchedulerPermittedIdentifiers in Info.plist.
    static let identifier = "com.leonascim.gosma.refresh"

    static func schedule() {
        let request = BGAppRefreshTaskRequest(identifier: identifier)
        request.earliestBeginDate = .now.addingTimeInterval(30 * 60)
        // Fails when the player turned Background App Refresh off (and in the simulator): the app then syncs when opened.
        try? BGTaskScheduler.shared.submit(request)
    }
}
