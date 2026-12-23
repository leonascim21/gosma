import DuelCore
import SwiftUI

struct ResultHeader: View {
    let match: Match
    let result: MatchResult
    @ScaledMetric(relativeTo: .largeTitle) private var titleSize = 46
    @AccessibilityFocusState private var isTitleFocused: Bool

    var body: some View {
        VStack(spacing: 8) {
            Text(title)
                .font(.system(size: titleSize, weight: .heavy, design: .rounded))
                .minimumScaleFactor(0.5)
                .foregroundStyle(.ink)
                .accessibilityAddTraits(.isHeader)
                .accessibilityFocused($isTitleFocused)
            Text(detail)
                .font(.copy)
                .foregroundStyle(.inkSoft)
            if match.couldStillWin {
                Text("\(rivalName)’s phone hasn’t sent its last minutes yet. If \(rivalName) fell first, you win.")
                    .font(.note)
                    .foregroundStyle(.inkSoft)
            }
        }
        .multilineTextAlignment(.center)
        .fixedSize(horizontal: false, vertical: true)
        .frame(maxWidth: .infinity)
        // The duel can end with nobody touching the screen, so VoiceOver has to be taken to the news.
        .task(id: result) { isTitleFocused = true }
    }

    private var rivalName: String { match.rival?.name ?? "Your rival" }

    private var title: String {
        switch result {
        case .won: "You win!"
        case .lost: "You’re a puddle"
        case .draw: "It’s a draw"
        }
    }

    private var detail: String {
        if match.couldStillWin { return "\(rivalName) is winning, for now." }
        return switch result {
        case .won: match.rival?.forfeitedAt == nil ? "\(rivalName) is a puddle now." : "\(rivalName) gave up."
        case .lost: match.me.forfeitedAt == nil ? "\(rivalName) wins this one." : "You gave up, so \(rivalName) wins."
        case .draw: "You both went down at the same instant."
        }
    }
}

/// Each number sits under the slime it belongs to.
struct ResultStats: View {
    let match: Match
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        VStack(spacing: 20) {
            let layout = typeSize.isAccessibilitySize
                ? AnyLayout(VStackLayout(spacing: 16)) : AnyLayout(HStackLayout(alignment: .top, spacing: 20))
            layout {
                stat(for: match.side)
                stat(for: match.side.opponent)
            }
            Text("Time that turned into hits")
                .font(.note)
                .foregroundStyle(.inkSoft)
        }
        .multilineTextAlignment(.center)
        .frame(maxWidth: .infinity)
    }

    private func stat(for side: Side) -> some View {
        let name = match.duel[side]?.name ?? ""
        return VStack(spacing: 2) {
            Text(match.minutesSpent(by: side).asScreenTime)
                .font(.heading)
                .lineLimit(1)
                .minimumScaleFactor(0.5)
                .foregroundStyle(.ink)
            Text(name)
                .font(.note)
                .foregroundStyle(.inkSoft)
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(name)
        .accessibilityValue(match.minutesSpent(by: side).asSpokenScreenTime)
    }
}

struct ResultActions: View {
    let match: Match
    @Environment(AppModel.self) private var model

    var body: some View {
        if match.isPractice {
            TapButton("Challenge a friend") { model.sheet = .setup(DuelRules()) }
                .buttonStyle(.primary)
            TapButton("Play again") { model.startPractice() }
                .buttonStyle(.secondary)
        } else if let offer = model.rematchOffer {
            let news = "\(offer.host.name) wants a rematch."
            Text(news)
                .font(.note)
                .foregroundStyle(.ink)
                .multilineTextAlignment(.center)
                .onAppear { AccessibilityNotification.Announcement(news).post() }
            TapButton("Accept rematch") { model.sheet = .join(code: offer.id) }
                .buttonStyle(.primary)
        } else {
            TapButton("Rematch") { model.sheet = .setup(match.rules) }
                .buttonStyle(.primary)
        }
        TapButton("Back to home", effect: .close) { model.leaveMatch() }
            .buttonStyle(.quiet)
    }
}
