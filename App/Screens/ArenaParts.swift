import DuelCore
import SlimeKit
import SwiftUI
import UserNotifications

/// Names and health, face to face like the slimes below them.
struct ArenaHeader: View {
    let match: Match
    let health: (Side) -> Int

    var body: some View {
        HStack(alignment: .top, spacing: 20) {
            meter(for: match.side, edge: .leading)
            meter(for: match.side.opponent, edge: .trailing)
        }
    }

    @ViewBuilder private func meter(for side: Side, edge: HorizontalAlignment) -> some View {
        if let fighter = match.duel[side] {
            HealthMeter(fighter: fighter, health: health(side), maxHealth: match.rules.maxHealth, edge: edge)
        }
    }
}

private struct HealthMeter: View {
    let fighter: Fighter
    let health: Int
    let maxHealth: Int
    let edge: HorizontalAlignment
    @ScaledMetric(relativeTo: .largeTitle) private var numberSize = 44

    var body: some View {
        VStack(alignment: edge, spacing: 4) {
            Text(fighter.name)
                .font(.label)
                .foregroundStyle(.inkSoft)
                .lineLimit(1)
                .minimumScaleFactor(0.5)
            Text("\(health)")
                .font(.system(size: numberSize, weight: .heavy, design: .rounded))
                .lineLimit(1)
                .minimumScaleFactor(0.5)
                .foregroundStyle(.ink)
                .contentTransition(.numericText(value: Double(health)))
            HealthBar(value: Double(health) / Double(maxHealth), color: fighter.look.color, edge: edge)
                .padding(.top, 2)
        }
        .frame(maxWidth: .infinity, alignment: Alignment(horizontal: edge, vertical: .top))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(fighter.name)
        .accessibilityValue("\(health) of \(maxHealth) health")
    }
}

/// Floats up as the blow lands, on the victim's outer side so the attacker doesn't cover it.
/// Starts halfway up the stage and rises 40 points, which keeps it clear of the names and health bars.
/// The director announces the hit, so VoiceOver skips this.
struct DamageNumber: View {
    let damage: Int
    let color: Color
    let edge: Alignment
    @State private var isLeaving = false
    @ScaledMetric(relativeTo: .largeTitle) private var size = 34
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        Text("−\(damage)")
            .font(.system(size: size, weight: .heavy, design: .rounded))
            .foregroundStyle(color)
            .offset(y: isLeaving && !reduceMotion ? -40 : 0)
            .animation(.easeOut(duration: 0.6), value: isLeaving)
            .opacity(isLeaving ? 0 : 1)
            .animation(.linear(duration: 0.25).delay(0.35), value: isLeaving)
            .padding(.horizontal, 12)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: edge)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
            .onAppear { isLeaving = true }
    }
}

/// What's wrong, the player's own timer, the rule, one offer, and the latest hits, in that order.
struct ArenaLog: View {
    let match: Match
    /// Nil until iOS has said, so the wrong offer never flashes by.
    @State private var canAskForAlerts: Bool?
    @ScaledMetric(relativeTo: .subheadline) private var rowHeight = 36
    @Environment(AppModel.self) private var model

    private struct Entry: Identifiable {
        let id: String
        let fighter: Fighter
        let hit: Hit
    }

    /// Only hits already acted out, so the list never spoils the replay.
    private var entries: [Entry] {
        Side.allCases
            .flatMap { side in
                match.visibleHits(of: side).compactMap { hit in
                    match.duel[side].map { Entry(id: hit.id, fighter: $0, hit: hit) }
                }
            }
            .sorted { $0.hit.date > $1.hit.date }
    }

    /// Counting also stops when the duel is over, which is no reason to warn anyone while the last hits play.
    private var isCounting: Bool { !match.isPractice && match.duel.phase == .active }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            if isCounting { TrackingNotice(match: match) }
            if !match.isPractice, let failure = model.syncFailure {
                Notice(text: failure.syncMessage) {
                    TextLink("Try again") { Task { await model.sync() } }
                }
            }
            VStack(alignment: .leading, spacing: 4) {
                if isCounting { TimerStatus() }
                Text(match.rules.price)
                    .accessibilityLabel(match.rules.spokenPrice)
                    .font(.note)
                    .foregroundStyle(.inkSoft)
            }
            if isCounting, match.me.isTracking { SetupOffer(canAskForAlerts: $canAskForAlerts) }
            TimelineView(.everyMinute) { timeline in
                VStack(spacing: 0) {
                    if entries.isEmpty {
                        Text(match.isPractice ? "Pick who’s been scrolling and see what happens." : "No hits yet. Keep it that way.")
                            .font(.note)
                            .foregroundStyle(.inkSoft)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    ForEach(entries.prefix(3)) { entry in
                        row(entry, now: timeline.date)
                    }
                }
                // Room for three from the start, so the slimes don't shift as the list grows.
                .frame(minHeight: rowHeight * 3, alignment: .top)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .animation(.settle, value: entries.map(\.id))
        .task {
            let settings = await UNUserNotificationCenter.current().notificationSettings()
            canAskForAlerts = settings.authorizationStatus == .notDetermined
        }
    }

    private func row(_ entry: Entry, now: Date) -> some View {
        let news = Text("\(entry.fighter.name) −\(entry.hit.damage)").foregroundStyle(.ink)
        let age = Text(entry.hit.date.ago(from: now)).foregroundStyle(.inkSoft)
        return HStack(spacing: 10) {
            Circle().fill(entry.fighter.look.color.base).frame(width: 10, height: 10)
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 8) {
                    news
                    Spacer(minLength: 0)
                    age
                }
                VStack(alignment: .leading, spacing: 0) {
                    news
                    age
                }
                .padding(.bottom, 12)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .font(.note)
        .frame(minHeight: rowHeight)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(entry.fighter.name) lost \(entry.hit.damage) health, \(entry.hit.date.ago(from: now))")
    }
}

/// Says so when someone's minutes aren't being counted.
private struct TrackingNotice: View {
    let match: Match
    @State private var picking = AppPicking()
    @Environment(AppModel.self) private var model

    var body: some View {
        Group {
            if !match.me.isTracking {
                if picking.wasDenied {
                    AccessProblem { Task { await reactivate() } }
                } else {
                    Notice(text: model.trackingFailure?.errorDescription ?? "Your minutes aren’t being counted.") {
                        TextLink(model.screenTime.selectionProblem != nil ? "Choose apps" : "Turn on") { Task { await reactivate() } }
                    }
                }
            }
            if let rival = match.rival, !rival.isTracking {
                Notice(text: "\(rival.name)’s minutes aren’t being counted. Ask them to open Gosma.")
            }
        }
        .appPicker(picking, model.screenTime)
        .onChange(of: picking.isPickerShown) { _, isShown in
            if !isShown { Task { await model.sync() } }
        }
    }

    private func reactivate() async {
        if model.screenTime.selectionProblem != nil {
            await picking.start(model.screenTime)
        } else if await picking.confirmAccess(model.screenTime) {
            await model.sync()
        }
    }
}

/// Where this player's own timer stands, and the way in or out.
private struct TimerStatus: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        TimelineView(.everyMinute) { timeline in
            if let timer = model.screenTime.timer {
                let left = timer.minutesLeft(at: timeline.date)
                if timer.isIn {
                    Notice(text: "You’re in. Next hit in \(left) min.", font: .label, announces: false) {
                        TextLink("I’m out", effect: .close) { Task { await model.screenTime.leave() } }
                    }
                } else {
                    let advice = timer.refillAdvice(at: timeline.date)
                    VStack(alignment: .leading, spacing: 4) {
                        Notice(
                            text: advice == nil ? "Your apps are blocked." : "\(left) min until your next hit.",
                            font: .label, announces: false
                        ) {
                            TextLink("Go in") { model.knock = .init() }
                        }
                        if let advice {
                            Text(advice).font(.note).foregroundStyle(.inkSoft)
                        }
                    }
                }
            }
        }
    }
}

/// Offers what makes the duel work better, one thing at a time: alerts first, and only then lets iOS ask.
private struct SetupOffer: View {
    @Binding var canAskForAlerts: Bool?
    @AppStorage("declinedAlerts") private var hasDeclinedAlerts = false
    @AppStorage("declinedShortcuts") private var hasDeclinedShortcuts = false
    @Environment(AppModel.self) private var model

    var body: some View {
        if canAskForAlerts == true, !hasDeclinedAlerts {
            Notice(text: "Want to know when your slime gets hit?", announces: false) {
                HStack(spacing: 16) {
                    TextLink("Notify me") {
                        Task {
                            _ = await model.screenTime.requestNotifications()
                            canAskForAlerts = false
                        }
                    }
                    TextLink("No thanks", effect: .close) { hasDeclinedAlerts = true }
                }
            }
        } else if canAskForAlerts != nil, !hasDeclinedShortcuts, !model.screenTime.hasRun(.opened) {
            Notice(text: "Have Gosma step in by itself, with Shortcuts.", announces: false) {
                HStack(spacing: 16) {
                    TextLink("Set up") { model.sheet = .shortcuts }
                    TextLink("No thanks", effect: .close) { hasDeclinedShortcuts = true }
                }
            }
        }
    }
}

/// Stands in for real screen time, so the game can be tried without a friend.
struct PracticeControls: View {
    let match: Match
    @State private var hasSeenPause = false
    @Environment(AppModel.self) private var model

    var body: some View {
        let rival = match.rival?.name ?? "Your rival"
        VStack(spacing: 12) {
            Text("Who just spent \(match.rules.minutesPerHit.asScreenTime) scrolling?")
                .font(.note)
                .foregroundStyle(.inkSoft)
                .multilineTextAlignment(.center)
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 12) { buttons(rival) }
                VStack(spacing: 8) { buttons(rival) }
            }
            .buttonStyle(.secondary)
        }
        .disabled(match.duel.phase != .active)
    }

    @ViewBuilder private func buttons(_ rival: String) -> some View {
        let time = match.rules.minutesPerHit.asSpokenScreenTime
        // An attack is heard right away, unless it has to wait for the one before.
        let attack: Effect? = match.pendingSteps.isEmpty ? nil : .click
        TapButton("You", effect: opensPause ? .click : attack, action: scroll)
            .accessibilityLabel("You just spent \(time) scrolling")
        TapButton(rival, effect: attack) { model.simulateHit(on: match.side.opponent) }
            .accessibilityLabel("\(rival) just spent \(time) scrolling")
    }

    /// The first time, the player meets the pause that a real duel puts in the way. Only once: they came to see a fight.
    private var opensPause: Bool { match.me.hits.isEmpty && !hasSeenPause }

    private func scroll() {
        if opensPause {
            hasSeenPause = true
            model.knock = .init()
        } else {
            model.simulateHit(on: match.side)
        }
    }
}
