import DuelCore
import SlimeKit
import SwiftUI

struct JoinView: View {
    @State var code: String
    @State private var invite: Duel?
    @State private var picking = AppPicking()
    @State private var isBusy = false
    @State private var problem: String?
    /// Read once: accepting makes it true while this sheet is still sliding away.
    @State private var isAlreadyDueling = false
    /// Whoever arrives with a code has nothing to type, unless it doesn't work.
    @State private var isOpeningLink: Bool
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss

    init(code: String) {
        _code = State(initialValue: code)
        _isOpeningLink = State(initialValue: !code.isEmpty)
    }

    var body: some View {
        NavigationStack {
            Group {
                if isAlreadyDueling {
                    alreadyDueling
                } else if let invite {
                    InviteDetails(invite: invite, picking: picking)
                        .transition(.opacity)
                } else if isOpeningLink {
                    ProgressView("Opening invite…")
                        .font(.note)
                        .foregroundStyle(.inkSoft)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else {
                    entry
                }
            }
            .background(.white)
            .navigationTitle(invite == nil && !isOpeningLink ? "Join a duel" : "Invite")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    TapButton("Close", systemImage: "xmark", effect: .close) { dismiss() }
                }
            }
        }
        .appPicker(picking, model.screenTime)
        .interactiveDismissDisabled(isBusy)
        .task {
            isAlreadyDueling = model.isBusy
            if !code.isEmpty, !isAlreadyDueling { await look() }
            isOpeningLink = false
        }
    }

    private var entry: some View {
        ActionScreen {
            VStack(alignment: .leading, spacing: Space.section) {
                Text("What’s the code?")
                    .font(.display)
                    .foregroundStyle(.ink)
                CodeField(code: $code)
                if let problem { Notice(text: problem) }
            }
            .padding(.horizontal, Space.margin)
            .padding(.vertical, 16)
        } actions: {
            TapButton("See invite") { Task { await look() } }
                .buttonStyle(.primary(isBusy: isBusy))
                .disabled(isBusy || code.count < InviteCode.length)
        }
        .onChange(of: code) { _, new in
            problem = nil
            if new.count == InviteCode.length { Task { await look() } }
        }
    }

    private var isStillInviting: Bool { model.match?.rival == nil }

    private var isOwnInvite: Bool { isStillInviting && InviteCode.normalize(code) == model.match?.duel.id }

    private var alreadyDueling: some View {
        ActionScreen {
            VStack(spacing: 8) {
                Spacer(minLength: 0)
                Text(isOwnInvite ? "This is your own invite" : isStillInviting ? "Your own invite is still open" : "You’re already in a duel")
                    .font(.heading)
                    .foregroundStyle(.ink)
                    .accessibilityAddTraits(.isHeader)
                Text(isOwnInvite ? "Send it to the rival you want to beat." : isStillInviting ? "You can only have one duel at a time." : "Finish it before you join another.")
                    .font(.copy)
                    .foregroundStyle(.inkSoft)
                Spacer(minLength: 0)
            }
            .multilineTextAlignment(.center)
            .padding(.horizontal, Space.section)
        } actions: {
            if let problem { Notice(text: problem) }
            if isStillInviting, !isOwnInvite {
                TapButton("Cancel mine and see theirs") { Task { await swapInvites() } }
                    .buttonStyle(.primary(isBusy: isBusy))
                    .disabled(isBusy)
            }
        }
    }

    private func swapInvites() async {
        isBusy = true
        defer { isBusy = false }
        do {
            // Theirs first: one that no longer works is no reason to give up mine.
            let theirs = try await model.openInvite(code: code)
            try await model.cancelInvite(keepingSheet: true)
            guard model.match == nil else {
                dismiss() // Someone accepted mine in the meantime.
                return
            }
            withAnimation(.settle) {
                invite = theirs
                isAlreadyDueling = false
            }
        } catch {
            fail(error)
        }
    }

    private func look() async {
        guard !isBusy else { return }
        problem = nil
        guard let code = InviteCode.normalize(code) else {
            problem = "That code isn’t right. Codes never use 0, 1, I, L, or O."
            return
        }
        isBusy = true
        defer { isBusy = false }
        do {
            let found = try await model.openInvite(code: code)
            withAnimation(.settle) { invite = found }
        } catch {
            fail(error)
        }
    }

    private func fail(_ error: DuelServiceError) {
        problem = error.logged().message
        // If only the network failed, the next sync brings the rival's rematch back.
        if model.rematchOffer?.id == code { model.rematchOffer = nil }
    }
}

/// One box per character, in front of one ordinary text field.
private struct CodeField: View {
    @Binding var code: String
    /// What was really typed. Rewriting the field at every key would drop letters typed quickly.
    @State private var typed = ""
    @FocusState private var isFocused: Bool
    @ScaledMetric(relativeTo: .title) private var letterSize = 30

    var body: some View {
        HStack(spacing: 5) {
            ForEach(0..<InviteCode.length, id: \.self) { index in
                if index == InviteCode.length / 2 { Color.clear.frame(width: 6, height: 1) }
                let letters = Array(code)
                Text(index < letters.count ? String(letters[index]) : " ")
                    .font(.system(size: letterSize, weight: .bold, design: .rounded))
                    .minimumScaleFactor(0.4)
                    .foregroundStyle(.ink)
                    .frame(maxWidth: .infinity, minHeight: 64)
                    .background(.fog, in: .rect(cornerRadius: 13))
                    .overlay {
                        RoundedRectangle(cornerRadius: 13)
                            .strokeBorder(.ink, lineWidth: 2.5)
                            .opacity(isFocused && index == min(letters.count, InviteCode.length - 1) ? 1 : 0)
                    }
            }
        }
        .accessibilityHidden(true)
        .overlay {
            TextField("", text: $typed)
                .keyboardType(.asciiCapable)
                .textInputAutocapitalization(.characters)
                .autocorrectionDisabled()
                .focused($isFocused)
                .foregroundStyle(.clear)
                .tint(.clear)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .contentShape(.rect)
                .accessibilityLabel("Eight-character code")
        }
        .onChange(of: typed) { _, new in
            code = Self.clean(new)
            if code.count == InviteCode.length { typed = code }
        }
        .onAppear {
            typed = code
            isFocused = code.isEmpty
        }
    }

    /// People paste the link, or even the whole message, as often as the bare code.
    private static func clean(_ input: String) -> String {
        if let start = input.range(of: "gosma://", options: .caseInsensitive) {
            let link = input[start.lowerBound...].prefix { !$0.isWhitespace }
            if let code = URL(string: String(link)).flatMap(InviteCode.code) { return code }
        }
        return String(input.uppercased().filter { $0.isASCII && ($0.isLetter || $0.isNumber) }.prefix(InviteCode.length))
    }
}

private struct InviteDetails: View {
    let invite: Duel
    let picking: AppPicking
    @State private var isAccepting = false
    @State private var isAskingToShare = false
    @AppStorage(SharingConsent.key) private var hasAgreedToShare = false
    @State private var failure: DuelServiceError?
    @Environment(AppModel.self) private var model

    private var hasApps: Bool { model.screenTime.selectionProblem == nil }

    var body: some View {
        ActionScreen {
            VStack(alignment: .leading, spacing: 24) {
                SlimeView(look: invite.host.look, mood: .happy)
                    .frame(height: 220)
                    .frame(maxWidth: .infinity)
                    .accessibilityLabel("\(invite.host.name)’s slime")
                VStack(alignment: .leading, spacing: 8) {
                    Text("\(invite.host.name) challenged you")
                        .font(.display)
                        .foregroundStyle(.ink)
                    Text("\(invite.rules.price) \(invite.rules.reset) You both start with \(invite.rules.maxHealth). First to hit zero loses.")
                        .accessibilityLabel("\(invite.rules.spokenPrice) \(invite.rules.spokenReset) You both start with \(invite.rules.maxHealth). First to hit zero loses.")
                        .font(.copy)
                        .foregroundStyle(.inkSoft)
                    Text(invite.rules.total)
                        .accessibilityLabel(invite.rules.spokenTotal)
                        .font(.note)
                        .foregroundStyle(.inkSoft)
                }
                .fixedSize(horizontal: false, vertical: true)
                AppsSection(picking: picking)
            }
            .padding(.horizontal, Space.margin)
            .padding(.vertical, 16)
        } actions: {
            if let failure { Notice(text: failure.message) }
            TapButton(hasApps ? "Accept duel" : "Choose apps") {
                if hasApps, !hasAgreedToShare { isAskingToShare = true; return }
                Task { await hasApps ? accept() : picking.start(model.screenTime) }
            }
            .buttonStyle(.primary(isBusy: isAccepting))
            .disabled(isAccepting)
            .sharingConsent(isPresented: $isAskingToShare) {
                hasAgreedToShare = true
                Task { await accept() }
            }
        }
    }

    private func accept() async {
        failure = nil
        isAccepting = true
        defer { isAccepting = false }
        do {
            try await model.acceptInvite(code: invite.id)
        } catch {
            failure = error.logged()
        }
    }
}
