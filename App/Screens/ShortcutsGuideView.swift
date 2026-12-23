import AppIntents
import SwiftUI

/// Walks the player through two Shortcuts automations. Apple lets no app create them, so all we can do is explain it well.
struct ShortcutsGuideView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL

    var body: some View {
        NavigationStack {
            ActionScreen {
                VStack(alignment: .leading, spacing: 28) {
                    Text("Gosma can step in the moment you open an app, and stop the clock when you leave. It takes two automations.")
                        .font(.copy)
                        .foregroundStyle(.inkSoft)
                    recipe(
                        "1. When an app opens", .opened,
                        steps: openingSteps
                    )
                    recipe(
                        "2. When you close it", .closed,
                        steps: [
                            "Do the same again, with only “Is Closed” chosen.",
                            "This time, add “Pause the timer” from Gosma.",
                        ]
                    )
                    Text("The duel works without this too. Your apps stay blocked until you ask to go in.")
                        .font(.note)
                        .foregroundStyle(.inkSoft)
                }
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, Space.margin)
                .padding(.vertical, 12)
            } actions: {
                Button("Open Shortcuts") { openURL(URL(string: "shortcuts://")!) }
                    .buttonStyle(.primary)
            }
            .background(.white)
            .navigationTitle("Set up Shortcuts")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close", systemImage: "xmark") { dismiss() }
                }
            }
        }
    }

    /// iOS 27 made automations part of a normal shortcut.
    private var openingSteps: [String] {
        if #available(iOS 27, *) {
            [
                "In Shortcuts, create a new shortcut.",
                "In the list of actions, open Automation and pick App.",
                "Choose the same apps you picked in Gosma, and “Is Opened”.",
                "Search for Gosma and add “Ask before opening”.",
                "Make sure the automation is on and runs without asking.",
            ]
        } else {
            [
                "In Shortcuts, open Automation, tap + and pick App.",
                "Choose the same apps you picked in Gosma.",
                "Tick only “Is Opened” and “Run Immediately”, then Next.",
                "Tap Create New Shortcut, search for Gosma and add “Ask before opening”.",
            ]
        }
    }

    private func recipe(_ title: String, _ automation: Automation, steps: [String]) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                Text(title)
                    .font(.heading)
                    .foregroundStyle(.ink)
                    .accessibilityAddTraits(.isHeader)
                Spacer(minLength: 0)
                // Only proof there is: Shortcuts called us at least once.
                if model.screenTime.hasRun(automation) {
                    Label("Working", systemImage: "checkmark")
                        .font(.note)
                        .foregroundStyle(.ink)
                }
            }
            ForEach(steps, id: \.self) { step in
                HStack(alignment: .firstTextBaseline, spacing: 12) {
                    Circle().fill(.hairline).frame(width: 8, height: 8)
                    Text(step).font(.copy).foregroundStyle(.ink)
                }
            }
        }
    }
}
