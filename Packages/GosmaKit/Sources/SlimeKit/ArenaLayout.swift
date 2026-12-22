import DuelCore
import SwiftUI

/// Fits the fight into whatever size the view gets. The camera eases back for the jump, so
/// resting slimes can be as large as the space allows and the apex still fits.
struct ArenaLayout {
    static let home = 84.0
    /// Half the floor, with room for a puddle on each side.
    static let halfWidth = home + 108
    private static let footroom = 18.0

    private let restingScale, leapingScale: Double
    private let floor: CGPoint

    init(size: CGSize, left: SlimeHat, right: SlimeHat) {
        let hat = max(Self.height(of: left), Self.height(of: right))
        let across = size.width / (Self.halfWidth * 2)
        restingScale = min(across, size.height / (122 + hat + Self.footroom))
        leapingScale = min(across, size.height / (280 + hat + Self.footroom))
        let slack = size.height - (190 + hat + Self.footroom) * restingScale
        floor = CGPoint(x: size.width / 2, y: size.height - Self.footroom * restingScale - max(slack, 0) * 0.4)
    }

    /// From slime space to the view.
    /// - leap: 0 resting framing, 1 pulled back for a jump.
    func transform(leap: Double, shake: Double) -> CGAffineTransform {
        let scale = mix(restingScale, leapingScale, leap)
        return CGAffineTransform(a: scale, b: 0, c: 0, d: scale, tx: floor.x, ty: floor.y + shake * scale)
    }

    static func height(of hat: SlimeHat) -> Double {
        switch hat {
        case .none: 20
        case .headphones: 14
        case .crown, .bow: 34
        case .sprout, .beanie: 42
        case .halo: 40
        case .partyHat, .wizard: 60
        }
    }
}
