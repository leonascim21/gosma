import DuelCore
import SwiftUI

struct DuelSetupView: View {
    @State var rules: DuelRules
    @State private var picking = AppPicking()
    @State private var isCreating = false
    @State private var isAskingToShare = false
    @AppStorage(SharingConsent.key) private var hasAgreedToShare = false
    @State private var failure: DuelServiceError?
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss

    private var hasApps: Bool { model.screenTime.selectionProblem == nil }

    var body: some View {
        NavigationStack {
            ActionScreen {
                VStack(alignment: .leading, spacing: 22) {
                    VStack(alignment: .leading, spacing: 8) {
                        RulesSentence(rules: rules)
                        Text(rules.total)
                            .accessibilityLabel(rules.spokenTotal)
                            .font(.note)
                            .foregroundStyle(.inkSoft)
                            .contentTransition(.numericText())
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    AppsSection(picking: picking)
                    ChoiceRow(title: "Minutes per hit", choices: DuelRules.minuteChoices, selection: $rules.minutesPerHit) { "\($0) minutes" }
                    ChoiceRow(title: "Minutes away to reset the timer", choices: DuelRules.cooldownChoices, selection: $rules.cooldownMinutes) { "\($0) minutes" }
                    ChoiceRow(title: "Damage per hit", choices: DuelRules.damageChoices, selection: $rules.damagePerHit) { "\($0) damage" }
                    ChoiceRow(title: "Starting health", choices: DuelRules.healthChoices, selection: $rules.maxHealth) { "\($0) health" }
                }
                .padding(.horizontal, Space.margin)
                .padding(.vertical, 12)
            } actions: {
                if let failure { Notice(text: failure.message) }
                TapButton(hasApps ? "Create invite" : "Choose apps") {
                    if hasApps, !hasAgreedToShare { isAskingToShare = true; return }
                    Task { await hasApps ? create() : picking.start(model.screenTime) }
                }
                .buttonStyle(.primary(isBusy: isCreating))
                .disabled(isCreating)
                .sharingConsent(isPresented: $isAskingToShare) {
                    hasAgreedToShare = true
                    Task { await create() }
                }
            }
            .background(.white)
            .navigationTitle("New duel")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    TapButton("Close", systemImage: "xmark", effect: .close) { dismiss() }
                }
            }
        }
        .appPicker(picking, model.screenTime)
        .interactiveDismissDisabled(isCreating)
    }

    private func create() async {
        failure = nil
        isCreating = true
        defer { isCreating = false }
        do {
            try await model.createDuel(rules: rules)
        } catch {
            failure = error.logged()
        }
    }
}

/// The whole game in one line, rewritten live as the numbers change.
struct RulesSentence: View {
    let rules: DuelRules

    var body: some View {
        Text("Every \(strong(rules.period ?? rules.minutesPerHit.asScreenTime)) in your apps costs \(strong("\(rules.damagePerHit)")) health. Stay out \(strong(rules.cooldownMinutes.asScreenTime)) to reset the timer.")
            .font(.display)
            .foregroundStyle(.inkSoft)
            .lineSpacing(2)
            .contentTransition(.numericText())
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityLabel("\(rules.spokenPrice) \(rules.spokenReset)")
    }

    private func strong(_ text: String) -> Text { Text(text).foregroundStyle(.ink) }
}
