import DuelCore
import SwiftUI

struct ResultHeader: View {
    let match: Match
    let result: MatchResult
    @ScaledMetric(relativeTo: .largeTitle) private var titleSize = 46

    var body: some View {
        VStack(spacing: 8) {
            Text(title)
                .font(.system(size: titleSize, weight: .heavy, design: .rounded))
                .minimumScaleFactor(0.5)
                .foregroundStyle(.ink)
                .accessibilityAddTraits(.isHeader)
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
            if let duration {
                Text("From invite to finish: \(duration)")
                    .font(.note)
                    .foregroundStyle(.inkSoft)
            }
        }
        .multilineTextAlignment(.center)
        .frame(maxWidth: .infinity)
    }

    private func stat(for side: Side) -> some View {
        VStack(spacing: 2) {
            Text(match.minutesSpent(by: side).asScreenTime)
                .accessibilityLabel(match.minutesSpent(by: side).asSpokenScreenTime)
                .font(.heading)
                .lineLimit(1)
                .minimumScaleFactor(0.5)
                .foregroundStyle(.ink)
            Text("\(match.duel[side]?.name ?? "")’s app time")
                .font(.note)
                .foregroundStyle(.inkSoft)
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
    }

    private var duration: String? {
        guard let end = match.endedAt else { return nil }
        let seconds = end.timeIntervalSince(match.duel.createdAt)
        guard seconds >= 60 else { return "less than a minute" }
        return Duration.seconds(seconds).formatted(
            .units(allowed: [.days, .hours, .minutes], width: .wide, maximumUnitCount: 2).locale(.unitedStates)
        )
    }
}

struct ResultActions: View {
    let match: Match
    @Environment(AppModel.self) private var model

    var body: some View {
        Button("Rematch") {
            if match.isPractice { model.startPractice() } else { model.sheet = .setup(match.rules) }
        }
        .buttonStyle(.primary)
        Button("Back to home") { model.leaveMatch() }
            .buttonStyle(.quiet)
    }
}
