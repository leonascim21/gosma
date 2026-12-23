import DuelCore
import SlimeKit
import SwiftUI

struct WaitingView: View {
    let match: Match
    @State private var hasCopied = false
    @State private var isConfirmingCancel = false
    @State private var isCancelling = false
    @State private var failure: DuelServiceError?
    @ScaledMetric(relativeTo: .largeTitle) private var codeSize = 60
    @Environment(AppModel.self) private var model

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
                    Text("Send this code to your rival.")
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
                if let problem = failure?.message ?? model.syncFailure?.waitingMessage { Notice(text: problem) }
                ShareLink(item: invitation, preview: SharePreview("Invite to a Gosma duel")) { Text("Send invite") }
                    .buttonStyle(.primary)
                Button(hasCopied ? "Copied" : "Copy code", action: copy)
                    .buttonStyle(.secondary)
                    .sensoryFeedback(.success, trigger: hasCopied) { _, copied in copied }
                Button("Cancel invite") { isConfirmingCancel = true }
                    .buttonStyle(.quiet)
                    .disabled(isCancelling)
                    .confirmationDialog("Cancel this invite?", isPresented: $isConfirmingCancel, titleVisibility: .visible) {
                        Button("Cancel invite", role: .destructive) { Task { await cancel() } }
                        Button("Keep waiting", role: .cancel) {}
                    } message: {
                        Text("Code \(InviteCode.spaced(code)) will stop working.")
                    }
            }
            .background(.white)
            .navigationTitle("Waiting for your rival")
            .navigationBarTitleDisplayMode(.inline)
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
