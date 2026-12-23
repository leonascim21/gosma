import DuelCore
import SlimeKit
import SwiftUI

/// Plays unseen hits one at a time. Health on screen only moves when a blow lands.
@Observable
final class ReplayDirector {
    private struct Playing {
        let step: BattleReplay.Step
        let attack: ArenaAttack
        var hasLanded = false
        var isOver = false
    }

    private var playing: Playing?
    @ObservationIgnored private let haptics = Haptics()

    var attack: ArenaAttack? { playing?.attack }
    /// False again once the attack is over, even if it was a knockout, which stays on stage.
    var isActing: Bool { playing.map { !$0.isOver } ?? false }
    /// The hit being acted out, from the frame it connects until the attacker is back in place.
    var landedStep: BattleReplay.Step? { playing.flatMap { $0.hasLanded ? $0.step : nil } }

    func health(of side: Side, in match: Match) -> Int {
        if let playing, playing.hasLanded, playing.step.victim == side { return playing.step.healthAfter }
        return match.visibleHealth(of: side)
    }

    func play(_ step: BattleReplay.Step, in match: Match) {
        haptics.prepare()
        playing = Playing(step: step, attack: ArenaAttack(
            id: step.id,
            attacker: step.victim == match.side ? .right : .left,
            isKnockout: step.isKnockout
        ))
    }

    func land(_ attack: ArenaAttack, in match: Match) {
        guard let step = playing?.step, attack.id == playing?.attack.id else { return }
        step.isKnockout ? haptics.knockout() : haptics.hit()
        withAnimation(.settle) { playing?.hasLanded = true }
        if let victim = match.duel[step.victim] {
            var news = AttributedString(step.isKnockout ? "\(victim.name) is a puddle now." : "\(victim.name) lost \(step.damage) health.")
            // The one line that explains the replay: no notice may cut it off.
            news.accessibilitySpeechAnnouncementPriority = .high
            AccessibilityNotification.Announcement(news).post()
        }
    }

    /// Ends the attack and returns the step to mark as seen. A knockout stays on stage: the
    /// health bars fade out right after it and must not fill up again on their way.
    func finish(_ attack: ArenaAttack) -> BattleReplay.Step? {
        guard let step = playing?.step, attack.id == playing?.attack.id else { return nil }
        if step.isKnockout { playing?.isOver = true } else { playing = nil }
        return step
    }
}
