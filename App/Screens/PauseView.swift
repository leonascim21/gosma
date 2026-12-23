import DuelCore
import FamilyControls
import ManagedSettings
import SlimeKit
import SwiftUI

/// Stands between the player and a chosen app: a breath, the price, and a choice.
struct PauseView: View {
    let match: Match
    let knock: SharedStore.Knock

    /// Long enough to notice what you were about to do.
    private static let breath = 5
    @State private var secondsToWait = breath
    @State private var isIn = false
    @State private var isOpening = false
    @State private var failure: String?
    @Environment(AppModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ActionScreen {
            VStack(spacing: 0) {
                Spacer(minLength: 0)
                SlimeView(look: match.me.look, mood: isIn ? .idle : .worried, vitality: vitality)
                    .frame(height: 300)
                    .scaleEffect(isBreathing ? 1.06 : 1, anchor: .bottom)
                    .animation(.easeInOut(duration: 2.5), value: isBreathing)
                Group {
                    if isIn { inside } else { question }
                }
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 20)
                .transition(.handover)
                Spacer(minLength: 0)
            }
            .padding(.horizontal, Space.section)
            .frame(maxWidth: .infinity)
        } actions: {
            if let failure { Notice(text: failure) }
            if isIn {
                Button("I changed my mind") {
                    Task {
                        await model.screenTime.leave(wentIn: false)
                        model.knock = nil
                    }
                }
                .buttonStyle(.secondary)
            } else {
                Button("Never mind") { model.knock = nil }
                    .buttonStyle(.primary)
                Button(secondsToWait > 0 ? "Open anyway in \(secondsToWait)" : "Open anyway", action: open)
                    .buttonStyle(.quiet)
                    .monospacedDigit()
                    .opacity(secondsToWait > 0 ? 0.45 : 1)
                    .disabled(secondsToWait > 0 || isOpening)
                    .accessibilityLabel("Open anyway")
            }
        }
        .background(.white)
        .animation(.settle, value: isIn)
        .task { await takeABreath() }
        .onChange(of: model.screenTime.timer?.pass == nil) { _, isOver in
            // Nobody went in, and the apps are blocked again.
            if isOver, isIn { model.knock = nil }
        }
        .accessibilityAddTraits(.isModal)
    }

    // MARK: Asking

    private var question: some View {
        TimelineView(.everyMinute) { timeline in
            VStack(spacing: 8) {
                appName
                Text("\(minutesLeft(at: timeline.date)) min until\nyour next hit")
                    .font(.display)
                    .foregroundStyle(.ink)
                    .accessibilityAddTraits(.isHeader)
                Text(advice(at: timeline.date))
                    .font(.copy)
                    .foregroundStyle(.inkSoft)
            }
        }
    }

    /// iOS never tells us which app it is, but it will draw its name.
    @ViewBuilder private var appName: some View {
        if let token = knock.app.flatMap({ try? JSONDecoder().decode(ApplicationToken.self, from: $0) }) {
            Label(token)
                .font(.label)
                .foregroundStyle(.ink)
        }
    }

    private func minutesLeft(at now: Date) -> Int {
        model.screenTime.timer?.minutesLeft(at: now) ?? match.rules.minutesPerHit
    }

    private func advice(at now: Date) -> String {
        if let refill = model.screenTime.timer?.refillsAt(from: now) {
            return "Stay out until \(refill.asClock) and it refills."
        }
        return "Then your slime loses \(match.rules.damagePerHit) health."
    }

    private var vitality: Double { Double(match.visibleHealth(of: match.side)) / Double(match.rules.maxHealth) }

    // MARK: In

    private var inside: some View {
        VStack(spacing: 8) {
            Text("The clock is ticking")
                .font(.display)
                .foregroundStyle(.ink)
                .accessibilityAddTraits(.isHeader)
            Text("Your apps are open. Swipe right along the bottom edge to go back, or open one again.")
                .font(.copy)
                .foregroundStyle(.inkSoft)
            if !Countdown.isAllowed {
                Text("To see the countdown there, allow Live Activities for Gosma in Settings.")
                    .font(.note)
                    .foregroundStyle(.inkSoft)
            }
        }
    }

    private func open() {
        isOpening = true
        Task {
            defer { isOpening = false }
            do {
                try await model.screenTime.letIn(look: match.me.look)
                failure = nil
                isIn = true
            } catch {
                failure = error.localizedDescription
            }
        }
    }

    // MARK: The breath

    /// In for half of it, out for the other half.
    private var isBreathing: Bool { !reduceMotion && !isIn && secondsToWait > Self.breath / 2 && secondsToWait < Self.breath }

    private func takeABreath() async {
        while secondsToWait > 0 {
            try? await Task.sleep(for: .seconds(1))
            guard !Task.isCancelled else { return }
            secondsToWait -= 1
        }
    }
}
