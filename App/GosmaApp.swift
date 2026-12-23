import DuelCloud
import DuelCore
import SlimeKit
import SwiftUI

@main
struct GosmaApp: App {
    @State private var model = launchModel()
    @State private var feedback = Feedback()
    @Environment(\.scenePhase) private var scenePhase

    init() { SystemChrome.useRoundedType() }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(model)
                .environment(feedback)
                .environment(\.slimeListener, feedback)
                .environment(\.locale, .unitedStates)
                .preferredColorScheme(.light)
        }
        .onChange(of: scenePhase) { _, phase in
            switch phase {
            case .active: model.clearNews()
            case .background:
                feedback.rest()
                scheduleRefresh()
            default: break
            }
        }
        .backgroundTask(.appRefresh(BackgroundRefresh.identifier)) {
            await refresh()
        }
    }

    private static func launchModel() -> AppModel {
        #if DEBUG
        if let sample = AppModel.sampleFromArguments() { return sample }
        #endif
        return AppModel(service: CloudKitDuelService(), screenTime: ScreenTimeController(), store: StateStore())
    }

    private func refresh() async {
        let before = model.match
        await model.sync()
        // The player may have opened the app in the meantime, and sees it there.
        if UIApplication.shared.applicationState == .background { model.announceNews(since: before) }
        scheduleRefresh()
    }

    /// Lets the rival see my hits or my last word, and a waiting host start counting, without opening the app.
    private func scheduleRefresh() {
        if model.needsBackgroundSync { BackgroundRefresh.schedule() }
    }
}
