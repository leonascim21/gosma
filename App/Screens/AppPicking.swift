import FamilyControls
import SwiftUI

/// Asks for Screen Time access when it's needed, then lets the player pick their apps.
@Observable
final class AppPicking {
    var isPickerShown = false
    private(set) var wasDenied = false

    func start(_ screenTime: ScreenTimeController) async {
        isPickerShown = await confirmAccess(screenTime)
    }

    func confirmAccess(_ screenTime: ScreenTimeController) async -> Bool {
        let isGranted = await screenTime.requestAccess()
        wasDenied = !isGranted
        return isGranted
    }
}

extension View {
    func appPicker(_ picking: AppPicking, _ screenTime: ScreenTimeController) -> some View {
        @Bindable var picking = picking
        @Bindable var screenTime = screenTime
        return familyActivityPicker(
            headerText: "Pick the apps that will cost you health. They’re blocked during a duel until you ask to go in. Only you can see this list.",
            isPresented: $picking.isPickerShown,
            selection: $screenTime.selection
        )
    }
}

/// Shows how many apps are at stake, why access is needed, and what to do if it was refused.
struct AppsSection: View {
    let picking: AppPicking
    @Environment(AppModel.self) private var model

    private var count: Int { model.screenTime.selectionCount }

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            TapButton {
                Task { await picking.start(model.screenTime) }
            } label: {
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 8) {
                        Text("Apps that cost health")
                        Spacer(minLength: 8)
                        choice
                    }
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Apps that cost health")
                        choice
                    }
                }
                .font(.label)
                .foregroundStyle(.ink)
                .multilineTextAlignment(.leading)
                .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
            }
            .buttonStyle(.pressable)

            if picking.wasDenied {
                AccessProblem { Task { await picking.start(model.screenTime) } }
            } else if model.screenTime.selectionProblem == .tooManySelected {
                Notice(text: ScreenTimeError.tooManySelected.errorDescription ?? "")
            } else {
                Text("During a duel they’re blocked until you ask to go in. No one sees which ones you pick, not even Gosma.")
                    .font(.note)
                    .foregroundStyle(.inkSoft)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private var choice: some View {
        HStack(spacing: 8) {
            Text(count == 0 ? "Choose" : "\(count) chosen")
            Image(systemName: "chevron.right").font(.footnote.weight(.bold))
        }
        .foregroundStyle(.inkSoft)
    }
}

/// Why Screen Time isn't available, and the way out: Settings if the player refused, otherwise another try.
struct AccessProblem: View {
    let retry: () -> Void
    @Environment(AppModel.self) private var model
    @Environment(\.openURL) private var openURL

    var body: some View {
        Notice(text: model.screenTime.accessError?.errorDescription ?? "Gosma needs Screen Time to count your minutes.") {
            if model.screenTime.access == .denied {
                TextLink("Open Settings") { openURL(URL(string: UIApplication.openSettingsURLString)!) }
            } else {
                TextLink("Try again", action: retry)
            }
        }
    }
}
