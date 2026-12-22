import DuelCore
import Foundation

/// VoiceOver descriptions. Kept out of the public API: how the app names things in its own UI
/// is the app's call.
extension SlimeLook {
    func spoken(mood: SlimeMood, vitality: Double) -> String {
        let extras = [hat.spokenName, eyewear.spokenName, neckwear.spokenName].compactMap(\.self)
        let outfit = extras.isEmpty ? "" : " with \(extras.formatted(.list(type: .and).locale(.init(identifier: "en_US"))))"
        let health = mood == .knockedOut ? "" : ", \(Int((vitality.clamped(to: 0...1) * 100).rounded()))% health"
        return "\(color.spokenName) slime\(outfit), \(mood.spokenName)\(health)"
    }
}

extension SlimeColor {
    fileprivate var spokenName: String {
        switch self {
        case .grape: "Purple"
        case .bubblegum: "Pink"
        case .cherry: "Red"
        case .tangerine: "Orange"
        case .lemon: "Yellow"
        case .lime: "Green"
        case .mint: "Teal"
        case .sky: "Blue"
        }
    }
}

extension SlimeMood {
    fileprivate var spokenName: String {
        switch self {
        case .idle: "calm"
        case .happy: "happy"
        case .attacking: "ready to pounce"
        case .hurt: "hurt"
        case .worried: "worried"
        case .knockedOut: "melted on the floor"
        case .victorious: "celebrating"
        }
    }
}

extension SlimeHat {
    var spokenName: String? {
        switch self {
        case .none: nil
        case .sprout: "a sprout"
        case .crown: "a crown"
        case .partyHat: "a party hat"
        case .beanie: "a beanie"
        case .wizard: "a wizard hat"
        case .bow: "a bow"
        case .halo: "a halo"
        case .headphones: "headphones"
        }
    }
}

extension SlimeEyewear {
    var spokenName: String? {
        switch self {
        case .none: nil
        case .roundGlasses: "round glasses"
        case .sunglasses: "sunglasses"
        case .heartGlasses: "heart glasses"
        case .monocle: "a monocle"
        case .eyepatch: "an eye patch"
        }
    }
}

extension SlimeNeckwear {
    var spokenName: String? {
        switch self {
        case .none: nil
        case .bowtie: "a bow tie"
        case .scarf: "a scarf"
        case .medal: "a medal"
        case .bell: "a bell"
        }
    }
}
