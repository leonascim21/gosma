import SwiftUI

/// The room a single slime needs, hat and hop included, so every look keeps the same scale.
enum SlimeStage {
    static let width = 208.0
    static let headroom = 172.0
    static let footroom = 18.0

    static func scale(in size: CGSize) -> Double {
        min(size.width / width, size.height / (headroom + footroom))
    }

    /// Floor point under the slime, in view coordinates.
    static func floor(in size: CGSize) -> CGPoint {
        let scale = scale(in: size), slack = size.height - (headroom + footroom) * scale
        return CGPoint(x: size.width / 2, y: size.height - footroom * scale - slack / 2)
    }

    static func enter(_ context: inout GraphicsContext, size: CGSize) {
        let floor = floor(in: size), scale = scale(in: size)
        context.translateBy(x: floor.x, y: floor.y)
        context.scaleBy(x: scale, y: scale)
    }
}
