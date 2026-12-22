import DuelCloud
import DuelCore
import SwiftUI

@main
struct GosmaApp: App {
    @State private var model = launchModel()
    @Environment(\.scenePhase) private var scenePhase

    init() { SystemChrome.useRoundedType() }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(model)
                .environment(\.locale, .unitedStates)
                .preferredColorScheme(.light)
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .background { scheduleRefresh() }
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
        await model.sync()
        scheduleRefresh()
    }

    /// Lets the rival see my hits, and a waiting host start counting, without opening the app.
    private func scheduleRefresh() {
        if model.isBusy { BackgroundRefresh.schedule() }
    }
}
