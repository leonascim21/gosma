import AppIntents
import FamilyControls
import ManagedSettings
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
                    if model.screenTime.selectionCount > 0 { YourApps(selection: model.screenTime.selection) }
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
                TapButton("Open Shortcuts") { openURL(URL(string: "shortcuts://")!) }
                    .buttonStyle(.primary)
            }
            .background(.white)
            .navigationTitle("Set up Shortcuts")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    TapButton("Close", systemImage: "xmark", effect: .close) { dismiss() }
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

/// What the player picked, to copy into Shortcuts. iOS draws the names; Gosma never learns them.
private struct YourApps: View {
    private enum Choice: Hashable {
        case app(ApplicationToken), category(ActivityCategoryToken), website(WebDomainToken)
    }

    let selection: FamilyActivitySelection
    @State private var isShowingAll = false

    /// Few enough to keep the steps close.
    private static let shownAtFirst = 8

    private var choices: [Choice] {
        selection.applicationTokens.map(Choice.app)
            + selection.categoryTokens.map(Choice.category)
            + selection.webDomainTokens.map(Choice.website)
    }

    var body: some View {
        let choices = choices
        let shown = isShowingAll ? choices : Array(choices.prefix(Self.shownAtFirst))
        VStack(alignment: .leading, spacing: 10) {
            Text("Your apps")
                .font(.heading)
                .foregroundStyle(.ink)
                .accessibilityAddTraits(.isHeader)
            ForEach(shown, id: \.self) { label(for: $0) }
                .font(.copy)
                .foregroundStyle(.ink)
            if shown.count < choices.count {
                TextLink("And \(choices.count - shown.count) more") { isShowingAll = true }
                    .font(.note)
                    .foregroundStyle(.ink)
                    .buttonStyle(.pressable)
            }
            Text(note)
                .font(.note)
                .foregroundStyle(.inkSoft)
        }
    }

    @ViewBuilder private func label(for choice: Choice) -> some View {
        switch choice {
        case .app(let token): Label(token)
        case .category(let token): Label(token)
        case .website(let token): Label(token)
        }
    }

    private var note: String {
        var lines = ["Only you can see this list."]
        if !selection.categoryTokens.isEmpty { lines.append("For a category, pick the apps you use from it.") }
        if !selection.webDomainTokens.isEmpty { lines.append("Shortcuts can’t step in on websites.") }
        return lines.joined(separator: " ")
    }
}
