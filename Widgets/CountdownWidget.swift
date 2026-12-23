import ActivityKit
import AppIntents
import DuelCore
import SlimeKit
import SwiftUI
import WidgetKit

@main
struct CountdownWidget: Widget {
    /// iOS cuts off whatever doesn't fit, and neither place can grow.
    fileprivate static let largestType = DynamicTypeSize.xxxLarge

    var body: some WidgetConfiguration {
        ActivityConfiguration(for: CountdownAttributes.self) { context in
            LockScreenCountdown(attributes: context.attributes, state: context.state.shown(isStale: context.isStale))
                .activityBackgroundTint(.white)
                .activitySystemActionForegroundColor(.black)
        } dynamicIsland: { context in
            let state = context.state.shown(isStale: context.isStale)
            return DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    SlimePortrait(look: context.attributes.look, mood: state.mood)
                        .frame(width: 64, height: 64)
                }
                DynamicIslandExpandedRegion(.trailing) {
                    Clock(state: state)
                        .font(.system(size: 38, weight: .bold, design: .rounded))
                        .multilineTextAlignment(.trailing)
                        .frame(maxHeight: .infinity)
                }
                DynamicIslandExpandedRegion(.bottom) {
                    HStack {
                        Caption(text: state.caption(damage: context.attributes.damage))
                            .foregroundStyle(.secondary)
                        Spacer(minLength: 8)
                        LeaveButton(fill: .white, text: .black)
                    }
                    .dynamicTypeSize(...Self.largestType)
                }
            } compactLeading: {
                SlimePortrait(look: context.attributes.look, mood: state.mood).frame(width: 26, height: 26)
            } compactTrailing: {
                Clock(state: state)
                    .font(.system(.body, design: .rounded, weight: .semibold))
                    .multilineTextAlignment(.trailing)
                    .frame(maxWidth: 52)
            } minimal: {
                SlimePortrait(look: context.attributes.look, mood: state.mood).frame(width: 24, height: 24)
            }
            .keylineTint(context.attributes.look.color.base)
        }
    }
}

private struct LockScreenCountdown: View {
    let attributes: CountdownAttributes
    let state: CountdownAttributes.ContentState
    private static let ink = Color(red: 0.090, green: 0.086, blue: 0.110)
    private static let inkSoft = Color(red: 0.40, green: 0.39, blue: 0.43)

    var body: some View {
        HStack(spacing: 14) {
            SlimePortrait(look: attributes.look, mood: state.mood)
                .frame(width: 76, height: 84)
            VStack(alignment: .leading, spacing: 6) {
                HStack(alignment: .center) {
                    Clock(state: state)
                        .font(.system(size: 40, weight: .bold, design: .rounded))
                        .foregroundStyle(Self.ink)
                    Spacer(minLength: 8)
                    LeaveButton(fill: Self.ink, text: .white)
                }
                bar
                Caption(text: state.caption(damage: attributes.damage))
                    .foregroundStyle(Self.inkSoft)
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 14)
        .dynamicTypeSize(...CountdownWidget.largestType)
        .environment(\.colorScheme, .light)
    }

    @ViewBuilder private var bar: some View {
        Group {
            if let paused = state.pausedAt {
                ProgressView(value: min(max(state.end.timeIntervalSince(paused) / state.end.timeIntervalSince(state.start), 0), 1))
            } else {
                ProgressView(timerInterval: state.start...state.end, countsDown: true, label: EmptyView.init, currentValueLabel: EmptyView.init)
            }
        }
        .tint(attributes.look.color.base)
        .accessibilityHidden(true)
    }
}

private struct Clock: View {
    let state: CountdownAttributes.ContentState

    var body: some View {
        text
            .monospacedDigit()
            .lineLimit(1)
            .minimumScaleFactor(0.5)
    }

    private var text: Text {
        guard let paused = state.pausedAt else { return Text(timerInterval: state.start...state.end, countsDown: true) }
        // `pauseTime` freezes a countdown at the time used, not the time left.
        return Text(Duration.seconds(max(0, state.end.timeIntervalSince(paused))), format: .time(pattern: .minuteSecond))
    }
}

private struct Caption: View {
    let text: String

    var body: some View {
        Text(text)
            .font(.system(.subheadline, design: .rounded, weight: .medium))
            .lineLimit(2)
            .minimumScaleFactor(0.8)
    }
}

private struct LeaveButton: View {
    let fill: Color
    let text: Color

    var body: some View {
        Button(intent: LeaveIntent()) {
            Text("I’m out")
                .font(.system(.subheadline, design: .rounded, weight: .bold))
                .foregroundStyle(text)
                .padding(.horizontal, 14)
                .frame(minHeight: 36)
                .background(fill, in: .capsule)
                // A near miss would open Gosma instead of stopping the clock.
                .frame(minHeight: 44)
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .fixedSize()
    }
}

private extension CountdownAttributes.ContentState {
    var mood: SlimeMood { pausedAt == nil ? .worried : .idle }

    /// iOS draws a paused countdown again when it goes stale, which is the moment the timer is full.
    func shown(isStale: Bool) -> Self {
        guard isStale, pausedAt != nil else { return self }
        var full = self
        full.pausedAt = start
        full.refillsAt = nil
        return full
    }

    /// Has to stay true at 0:00 and after the player leaves, because nothing can change it then.
    func caption(damage: Int) -> String {
        if let refillsAt {
            return "Stay out until \(refillsAt.roundedUpToMinute.formatted(date: .omitted, time: .shortened)) to refill"
        }
        if pausedAt != nil { return "Your timer is full again" }
        return "Then −\(damage) health if you’re still in"
    }
}
