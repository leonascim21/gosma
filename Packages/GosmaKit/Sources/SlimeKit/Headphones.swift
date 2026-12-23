import SwiftUI

extension HatArt {
    /// Cup centres in hat space, following the sides of the body.
    private var ears: (left: Vec, right: Vec) {
        let sides = frame.sides(at: -60)
        let half = (sides.right.x - sides.left.x) / 2
        let drop = ((sides.left.y + sides.right.y) / 2 - frame.headTop.y).clamped(to: 12...46)
        return (Vec(-half - 1, drop), Vec(half + 1, drop))
    }

    func drawBand(in context: GraphicsContext) {
        let (left, right) = ears
        var band = Path()
        band.move(to: left.point)
        band.addCurve(to: pt(0, -8), control1: pt(left.x - 2, left.y - 34), control2: pt(left.x * 0.6, -8))
        band.addCurve(to: right.point, control1: pt(right.x * 0.6, -8), control2: pt(right.x + 2, right.y - 34))
        context.line(band, Material.coal.deep.color, 9)
        context.line(band, Material.coal.base.color, 6.5)
        context.at(pt(-1, -2.4)) { $0.line(band.trimmedPath(from: 0.24, to: 0.47), .white.opacity(0.55), 1.8) }
    }

    func drawCups(in context: GraphicsContext) {
        let (left, right) = ears
        for (ear, side) in [(left, -1.0), (right, 1.0)] {
            context.at(ear.point, angle: side * 0.08, scale: Vec(side, 1)) { context in
                context.solid(Path(roundedRect: CGRect(x: -10, y: -15, width: 13, height: 30), cornerRadius: 6.5), .coal)
                context.solid(Path(roundedRect: CGRect(x: -4, y: -17, width: 14, height: 34), cornerRadius: 7), .rose)
                context.fill(Path(ellipseAt: pt(1.2, -7), 1.9, 5.5), with: .color(.white.opacity(0.7)))
            }
        }
    }
}
