import CloudKit
import DuelCore

extension DuelServiceError {
    /// Anything worth trying again later, including a busy server, is `.offline`: for the player it is
    /// the same situation, and the duel keeps working locally until the next sync.
    init(_ error: any Error) {
        switch error {
        case let error as DuelServiceError:
            self = error
        case let error as CKError:
            self.init(error)
        case is URLError:
            self = .offline
        default:
            self = .unknown(error.localizedDescription)
        }
    }

    private init(_ error: CKError) {
        switch error.code {
        case .partialFailure:
            let causes = (error.partialErrorsByItemID ?? [:]).values
            // `batchRequestFailed` only says that a neighbour failed.
            let cause = causes.first { ($0 as? CKError)?.code != .batchRequestFailed }
            self = cause.map(DuelServiceError.init) ?? .unknown("CKError partialFailure")
        case .networkUnavailable, .networkFailure, .serverResponseLost,
             .serviceUnavailable, .requestRateLimited, .zoneBusy:
            self = .offline
        case .notAuthenticated, .accountTemporarilyUnavailable, .managedAccountRestricted:
            self = .notSignedIn
        case .unknownItem:
            self = .notFound
        default:
            self = .unknown("CKError \(error.code.rawValue): \(error.localizedDescription)")
        }
    }
}

extension CKError {
    /// Seconds to wait before one more attempt, or nil when retrying right away is pointless.
    var retryDelay: TimeInterval? {
        switch code {
        case .serviceUnavailable, .requestRateLimited, .zoneBusy, .serverResponseLost: retryAfterSeconds ?? 1
        default: nil
        }
    }
}
