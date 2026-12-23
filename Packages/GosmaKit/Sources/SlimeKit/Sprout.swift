import SwiftUI

extension HatArt {
    func drawSprout(in context: GraphicsContext) {
        let sway = angle * 1.2 + 0.07 * sin(time * 1.9)
        var stem = Path()
        stem.move(to: pt(-0.5, 5))
        stem.addQuadCurve(to: pt(sway * 14, -19), control: pt(-2.5, -8))
        context.line(stem, Material.leaf.deep.color, 6)
        context.line(stem, Material.leaf.base.color, 3.6)
        context.at(pt(sway * 14, -18), angle: sway) { context in
            drawLeaf(length: 27, angle: -0.42, in: context)
            context.at(.zero, scale: Vec(-1, 1)) { drawLeaf(length: 21, angle: -0.68, in: $0) }
        }
    }

    private func drawLeaf(length: Double, angle: Double, in context: GraphicsContext) {
        context.at(.zero, angle: angle) { context in
            var leaf = Path()
            leaf.move(to: .zero)
            leaf.addCurve(to: pt(length, 1), control1: pt(length * 0.2, -length * 0.55), control2: pt(length * 0.8, -length * 0.5))
            leaf.addCurve(to: .zero, control1: pt(length * 0.75, length * 0.38), control2: pt(length * 0.25, length * 0.3))
            context.solid(leaf, .leaf)
            var vein = Path()
            vein.move(to: pt(2, 0))
            vein.addQuadCurve(to: pt(length * 0.82, 0), control: pt(length * 0.45, -length * 0.08))
            context.line(vein, Material.leaf.light.color, 1.5)
            context.fill(Path(ellipseAt: pt(length * 0.42, -length * 0.21), length * 0.15, length * 0.05), with: .color(.white.opacity(0.65)))
        }
    }
}
