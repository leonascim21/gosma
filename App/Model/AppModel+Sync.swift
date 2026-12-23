import DuelCore
import Foundation
import os

extension AppModel {
    /// Runs while the app is in front: catches up right away, then keeps an eye on the rival.
    func stayInSync() async {
        isCatchingUp = isBusy
        let deadline = Task {
            try? await Task.sleep(for: .seconds(4))
            isCatchingUp = false
        }
        while !Task.isCancelled {
            await sync()
            deadline.cancel()
            isCatchingUp = false
            try? await Task.sleep(for: .seconds(20))
        }
    }

    func sync() async {
        guard !isSyncing else {
            needsAnotherSync = true
            return
        }
        isSyncing = true
        defer { isSyncing = false }
        repeat {
            needsAnotherSync = false
            await syncOnce()
        } while needsAnotherSync && !Task.isCancelled
    }

    private func syncOnce() async {
        do {
            // Never leave apps blocked for a duel this phone no longer knows.
            if let timer = screenTime.timer, timer.duelID != match?.duel.id { screenTime.stopMonitoring() }
            await screenTime.refresh()
            collectHits()
            if let match, !match.isPractice {
                let remote = try await service.fetch(code: match.duel.id)
                // The player may have left this duel while we were waiting.
                if self.match?.duel.id == match.duel.id {
                    saved.match?.adopt(remote)
                    updateTracking()
                    try await publishChanges()
                }
                syncFailure = nil
                await lookForRematch()
            }
        } catch {
            guard !Task.isCancelled else { return }
            syncFailure = error.logged()
            updateTracking()
        }
        await emptyOutbox()
    }

    private func collectHits() {
        guard let match, !match.isPractice, match.rival != nil else { return }
        let hits = screenTime.recordedHits(duelID: match.duel.id)
        saved.match?.updateMe { $0.merge(hits) }
    }

    /// Apps are only blocked, and minutes only count, while both players are in: watching starts at the first sync
    /// that sees the rival and stops with the duel.
    func updateTracking() {
        collectHits() // The last one may have landed while we were on the network, and ended the duel.
        guard let match, !match.isPractice else { return }
        switch match.duel.phase {
        case .waitingForRival:
            break
        case .active:
            if !screenTime.isMonitoring(duelID: match.duel.id) {
                do {
                    screenTime.share(match.me.look)
                    try screenTime.startMonitoring(duelID: match.duel.id, rules: match.rules)
                    trackingFailure = nil
                } catch {
                    trackingFailure = error as? ScreenTimeError ?? .couldNotStart
                    Logger.app.error("Couldn't start monitoring: \(error)")
                }
            }
            let isTracking = screenTime.isMonitoring(duelID: match.duel.id)
            saved.match?.updateMe { $0.isTracking = isTracking }
        case .finished:
            knock = nil
            screenTime.stopMonitoring()
            // Also tells the rival that no hit of mine is still on its way.
            saved.match?.updateMe { $0.isTracking = false }
        }
    }

    private func publishChanges() async throws(DuelServiceError) {
        guard let match, match.hasUnsentChanges else { return }
        let me = match.me
        try await service.publish(me, side: match.side, code: match.duel.id)
        if self.match?.duel.id == match.duel.id { saved.match?.published = me }
    }

    /// Last, and never failing: old news must not hold up the duel being played.
    private func emptyOutbox() async {
        for parcel in saved.outbox {
            do throws(DuelServiceError) {
                try await service.publish(parcel.fighter, side: parcel.side, code: parcel.code)
            } catch .notFound {
                // That duel no longer exists, so there is nobody left to tell.
            } catch {
                continue
            }
            saved.outbox.removeAll { $0 == parcel }
        }
    }
}
