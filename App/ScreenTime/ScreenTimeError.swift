import DeviceActivity
import FamilyControls
import Foundation

nonisolated enum ScreenTimeError: LocalizedError, Hashable {
    case nothingSelected
    case tooManySelected
    case permissionNeeded
    case permissionCanceled
    case passcodeMissing
    case accountNotSupported
    case otherAppInControl
    case offline
    case unavailable
    case couldNotStart

    var errorDescription: String? {
        switch self {
        case .nothingSelected: "Choose at least one app, category, or website that costs health."
        case .tooManySelected: "iOS can only block 50 apps one by one. Choose whole categories instead."
        case .permissionNeeded: "Gosma needs Screen Time to count your minutes. Allow it in Settings > Screen Time."
        case .permissionCanceled: "Gosma can’t count your minutes without Screen Time."
        case .passcodeMissing: "Set a passcode on this iPhone to use Screen Time."
        case .accountNotSupported: "Sign in to iCloud on this iPhone to use Screen Time."
        case .otherAppInControl: "Another app already controls Screen Time on this iPhone."
        case .offline: "You’re offline, so Screen Time can’t be turned on. Try again in a bit."
        case .unavailable: "Screen Time isn’t available on this device."
        case .couldNotStart: "iOS didn’t start counting your minutes. Try again."
        }
    }

    init(authorization error: any Error) {
        switch error as? FamilyControlsError {
        case .authorizationCanceled: self = .permissionCanceled
        case .authenticationMethodUnavailable: self = .passcodeMissing
        case .invalidAccountType: self = .accountNotSupported
        case .authorizationConflict: self = .otherAppInControl
        case .networkError: self = .offline
        default: self = .unavailable
        }
    }

    init(monitoring error: any Error) {
        self = error as? DeviceActivityCenter.MonitoringError == .unauthorized ? .permissionNeeded : .couldNotStart
    }
}
