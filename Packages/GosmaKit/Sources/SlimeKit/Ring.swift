import SwiftUI

/// A level circle around the slime. We look down on it a little, so it shows as a flat ellipse:
/// the front half dips below its middle, the back half rises behind the goo.
struct Ring: Sendable {
    /// Height of every such ellipse over its width. One camera for the body and all it wears.
    static let tip = 0.2

    var tip = Self.tip

    let left, right: Vec

    init(left: Vec, right: Vec, tip: Double = Self.tip) { (self.left, self.right, self.tip) = (left, right, tip) }

    /// A level ring around `center`, for things drawn in their own space.
    init(center: Vec = .zero, half: Double) { self.init(left: center - Vec(half, 0), right: center + Vec(half, 0)) }

    var center: Vec { (left + right) / 2 }
    var half: Double { (right - left).length / 2 }
    var angle: Double { atan2(right.y - left.y, right.x - left.x) }

    /// `turn` 0 is the right edge, π/2 the front, π the left edge, 3π/2 the back.
    func point(_ turn: Double) -> Vec {
        let across = (right - left) / 2
        return center + across * cos(turn) + across.perpendicular * (tip * sin(turn))
    }

    /// The same ring made wider by `growth` on each side, and lower by `drop`.
    func grown(_ growth: Double, drop: Double = 0) -> Ring {
        let across = right - left, length = max(across.length, 0.001)
        let out = across / length * growth, down = across.perpendicular / length * drop
        var ring = Ring(left: left - out + down, right: right + out + down)
        ring.tip = tip
        return ring
    }

    /// Points along the ring from one `turn` to another.
    func arc(from start: Double, to end: Double, steps: Int = 24) -> [CGPoint] {
        (0...steps).map { point(mix(start, end, Double($0) / Double(steps))).point }
    }

    /// The half we see, from left to right.
    var front: [CGPoint] { arc(from: .pi, to: 0) }
    /// The half behind the slime, from left to right.
    var back: [CGPoint] { arc(from: .pi, to: 2 * .pi) }
}
