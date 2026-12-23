import DuelCore
import SlimeKit
import SwiftUI

struct WaitingView: View {
    let match: Match
    @State private var hasCopied = false
    @State private var isConfirmingCancel = false
    @State private var isCancelling = false
    @State private var failure: DuelServiceError?
    @State private var canAskForNotifications = false
    @ScaledMetric(relativeTo: .largeTitle) private var codeSize = 60
    @Environment(AppModel.self) private var model
    @Environment(Feedback.self) private var feedback

    private var code: String { match.duel.id }
    private var invitation: String {
        "I’m challenging you to a slime duel on Gosma. Whoever can’t stay off their apps ends up a puddle.\n\nGet the app, tap “Enter a code,” and type \(InviteCode.spaced(code)).\n\nAlready have Gosma? \(InviteCode.link(for: code).absoluteString)"
    }

    var body: some View {
        NavigationStack {
            ActionScreen {
                VStack(spacing: 0) {
                    Spacer(minLength: 0)
                    SlimeView(look: match.me.look)
                        .frame(height: 220)
                        .accessibilityHidden(true)
                    Text(InviteCode.spaced(code))
                        .font(.system(size: codeSize, weight: .heavy, design: .rounded))
                        .tracking(2)
                        .lineLimit(1)
                        .minimumScaleFactor(0.4)
                        .foregroundStyle(.ink)
                        .textSelection(.enabled)
                        .padding(.top, 24)
                        .accessibilityLabel("Invite code")
                        .accessibilityValue(code.map(String.init).joined(separator: " "))
                    Text(whatToDo)
                        .font(.copy)
                        .foregroundStyle(.ink)
                        .padding(.top, 8)
                    Text("No minutes count until they accept. Open Gosma now and then to see if they have.")
                        .font(.note)
                        .foregroundStyle(.inkSoft)
                        .padding(.top, 12)
                    Spacer(minLength: 0)
                }
                .multilineTextAlignment(.center)
                .padding(.horizontal, Space.section)
            } actions: {
                notice
                ShareLink(item: invitation, preview: SharePreview("Invite to a Gosma duel")) { Text("Send invite") }
                    .buttonStyle(.primary)
                    // The system's own button, so listen in.
                    .simultaneousGesture(TapGesture().onEnded { feedback.play(.click) })
                // No tap of its own: the one that says it worked is enough.
                TapButton(hasCopied ? "Copied" : "Copy code", effect: Effect(sound: .click), action: copy)
                    .buttonStyle(.secondary)
                    .sensoryFeedback(.success, trigger: hasCopied) { _, copied in copied && feedback.areHapticsOn }
                TapButton("Cancel invite", effect: .close) { isConfirmingCancel = true }
                    .buttonStyle(.quiet)
                    .disabled(isCancelling)
                    .confirmationDialog("Cancel this invite?", isPresented: $isConfirmingCancel, titleVisibility: .visible) {
                        Button("Cancel invite", role: .destructive) {
                            feedback.play(.close)
                            Task { await cancel() }
                        }
                        Button("Keep waiting", role: .cancel) { feedback.play(.close) }
                    } message: {
                        Text("Code \(InviteCode.spaced(code)) will stop working.")
                    }
            }
            .background(.white)
            .navigationTitle("Waiting for your rival")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) { FeedbackMenu() }
            }
        }
        .task { canAskForNotifications = await model.screenTime.canAskForNotifications() }
    }

    private var whatToDo: String {
        guard let last = match.rematchOf else { return "Send this code to your rival." }
        return "\(last.rivalName) will see this in Gosma, with your last result. You can also send the code."
    }

    /// One thing at a time, the most pressing first.
    @ViewBuilder private var notice: some View {
        if let problem = failure?.message ?? model.syncFailure?.waitingMessage {
            Notice(text: problem)
        } else if let offer = model.rematchOffer {
            Notice(text: "\(offer.host.name) asked for a rematch too.") {
                TextLink("See theirs") { model.sheet = .join(code: offer.id) }
            }
        } else if canAskForNotifications {
            Notice(text: "Want to know when they accept?") {
                TextLink("Notify me") {
                    Task {
                        _ = await model.screenTime.requestNotifications()
                        canAskForNotifications = false
                    }
                }
            }
        }
    }

    private func copy() {
        UIPasteboard.general.string = code
        hasCopied = true
        Task {
            try? await Task.sleep(for: .seconds(2))
            hasCopied = false
        }
    }

    private func cancel() async {
        isCancelling = true
        defer { isCancelling = false }
        do {
            try await model.cancelInvite()
        } catch {
            failure = error.logged()
        }
    }
}
