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
    @State private var isStaying = false
    @State private var failure: String?
    @Environment(AppModel.self) private var model
    @Environment(Feedback.self) private var feedback
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ActionScreen {
            VStack(spacing: 0) {
                Spacer(minLength: 0)
                SlimeView(look: match.me.look, mood: isStaying ? .happy : isIn ? .idle : .worried, vitality: vitality)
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
            if isIn, match.isPractice {
                // The attack is next, and loud enough.
                TapButton("Skip \(match.rules.minutesPerHit.asScreenTime)", effect: nil) {
                    model.knock = nil
                    model.simulateHit(on: match.side)
                }
                .buttonStyle(.primary)
                .accessibilityLabel("Skip \(match.rules.minutesPerHit.asSpokenScreenTime)")
            } else if isIn {
                TapButton("I changed my mind", effect: .close) {
                    Task {
                        await model.screenTime.leave(wentIn: false)
                        model.knock = nil
                    }
                }
                .buttonStyle(.secondary)
            } else {
                TapButton("Never mind", effect: nil, action: stay)
                    .buttonStyle(.primary)
                TapButton(secondsToWait > 0 ? "Open anyway in \(secondsToWait)" : "Open anyway", action: open)
                    .buttonStyle(.quiet)
                    .monospacedDigit()
                    .disabled(secondsToWait > 0 || isOpening || isStaying)
                    .accessibilityLabel("Open anyway")
                    .accessibilityHint(secondsToWait > 0 ? "Available in a few seconds" : "")
            }
        }
        .background(.white)
        .animation(.settle, value: isIn)
        .task { await takeABreath() }
        // Not on the way out: one swell lasts for the whole breath.
        .onChange(of: isBreathing) { if isBreathing { feedback.breathe() } }
        .onDisappear { feedback.stopBreathing() }
        .onChange(of: timer?.pass == nil) { _, isOver in
            // Nobody went in, and the apps are blocked again.
            if isOver, isIn { model.knock = nil }
        }
        .accessibilityAddTraits(.isModal)
    }

    /// Nil in practice, which goes by the rules alone and never touches the real apps.
    private var timer: DamageTimer? { match.isPractice ? nil : model.screenTime.timer }

    // MARK: Asking

    private var question: some View {
        TimelineView(.everyMinute) { timeline in
            VStack(spacing: 8) {
                appName
                    .font(.label)
                    .foregroundStyle(.ink)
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
        if match.isPractice {
            Text("Say you just opened one of your apps.")
        } else if let token = knock.app.flatMap({ try? JSONDecoder().decode(ApplicationToken.self, from: $0) }) {
            Label(token)
        }
    }

    private func minutesLeft(at now: Date) -> Int {
        timer?.minutesLeft(at: now) ?? match.rules.minutesPerHit
    }

    private func advice(at now: Date) -> String {
        let refill = timer?.refillAdvice(at: now)
        // Every hit counts here, also those the player hasn't watched yet.
        let health = match.me.health(under: match.rules)
        if health <= match.rules.damagePerHit {
            return ["That hit would finish your slime.", refill].compactMap(\.self).joined(separator: " ")
        }
        return refill ?? "Then your slime drops from \(health) to \(health - match.rules.damagePerHit)."
    }

    private var vitality: Double { Double(match.visibleHealth(of: match.side)) / Double(match.rules.maxHealth) }

    /// The choice the game is for gets a happy slime, for a moment, before the screen goes.
    private func stay() {
        guard !isStaying, !isOpening else { return }
        isStaying = true
        feedback.stopBreathing()
        feedback.play(.cheer)
        Task {
            try? await Task.sleep(for: .milliseconds(500))
            // Someone may have knocked again in the meantime.
            if model.knock == knock { model.knock = nil }
        }
    }

    // MARK: In

    private var inside: some View {
        VStack(spacing: 8) {
            Text("The clock is ticking")
                .font(.display)
                .foregroundStyle(.ink)
                .accessibilityAddTraits(.isHeader)
            Text(match.isPractice
                ? "In a real duel, your apps would open now. Leaving doesn’t reset the timer, but staying out for \(match.rules.cooldownMinutes.asScreenTime) does."
                : "Your apps are open. Swipe right along the bottom edge to go back, or open one again.")
                .font(.copy)
                .foregroundStyle(.inkSoft)
            if !match.isPractice, !Countdown.isAllowed {
                Text("To see the countdown there, allow Live Activities for Gosma in Settings.")
                    .font(.note)
                    .foregroundStyle(.inkSoft)
            }
        }
    }

    private func open() {
        feedback.stopBreathing()
        guard !match.isPractice else { return isIn = true }
        failure = nil
        isOpening = true
        Task {
            defer { isOpening = false }
            do {
                try await model.screenTime.letIn(look: match.me.look)
                isIn = true
            } catch {
                failure = error.localizedDescription
            }
        }
    }

    // MARK: The breath

    /// In for half of it, out for the other half.
    private var isBreathing: Bool { !reduceMotion && !isIn && !isStaying && secondsToWait > Self.breath / 2 && secondsToWait < Self.breath }

    private func takeABreath() async {
        while secondsToWait > 0 {
            try? await Task.sleep(for: .seconds(1))
            guard !Task.isCancelled else { return }
            secondsToWait -= 1
        }
        guard !isStaying else { return }
        var news = AttributedString("Open anyway is available.")
        news.accessibilitySpeechAnnouncementPriority = .low
        AccessibilityNotification.Announcement(news).post()
    }
}
