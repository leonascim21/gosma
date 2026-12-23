import DuelCore

/// A rematch is an ordinary invite whose code is also left in the duel that just ended, where the rival's phone finds it.
extension AppModel {
    func lookForRematch() async {
        guard let match, !match.isPractice else { return }
        var rival: Fighter?
        if match.duel.isOver {
            rival = match.rival
        } else if match.rival == nil, let last = match.rematchOf, last.side == .guest {
            // Both may have asked at the same time. Only the guest of the last duel is told: if each took
            // the other's invite, they would both cancel their own and be left with none.
            rival = await fighter(last.side.opponent, code: last.code)
        }
        let offer = await openRematch(from: rival)
        // The player may have left this duel, or the app, while we were waiting.
        if self.match?.duel.id == match.duel.id, !Task.isCancelled { rematchOffer = offer }
    }

    /// Asks again before a second invite is created: the rival may have just sent theirs.
    func latestRematchOffer() async -> Duel? {
        guard let match, !match.isPractice, match.duel.isOver else { return nil }
        return await openRematch(from: fighter(match.side.opponent, code: match.duel.id))
    }

    private func fighter(_ side: Side, code: String) async -> Fighter? {
        try? await service.fetch(code: code)[side]
    }

    /// Nil when the invite was cancelled, taken or played. Codes arrive from the network, so one that leads
    /// to somebody else's duel is no rematch either.
    private func openRematch(from rival: Fighter?) async -> Duel? {
        guard let rival, let code = rival.rematch, let invite = try? await openInvite(code: code) else { return nil }
        return invite.host.id == rival.id ? invite : nil
    }
}
