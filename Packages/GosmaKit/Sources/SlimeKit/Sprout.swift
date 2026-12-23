import SwiftUI

/// A seedling rooted in the goo, which swells up around its foot. It never leaves the head.
extension HatArt {
    /// Goo pulled up around the stem. It leaves the outline of the head smoothly on both sides.
    var swelling: Path {
        let outline = frame.outline, count = outline.count
        let left = outline[count - 2], right = outline[2]
        let up = Vec(0, -1).rotated(by: rootAngle), across = up.perpendicular, crest = frame.headTop + up * 7
        var swelling = Path()
        swelling.move(to: left.point)
        swelling.addCurve(to: (crest - across * 4).point, control1: mix(left, outline[count - 1], 1.25).point,
                          control2: (crest - across * 10 - up * 1.8).point)
        swelling.addQuadCurve(to: (crest + across * 4).point, control: (crest + up * 1.2).point)
        swelling.addCurve(to: right.point, control1: (crest + across * 10 - up * 1.8).point,
                          control2: mix(right, outline[1], 1.25).point)
        swelling.addLine(to: (frame.headTop - up * 14).point)
        swelling.closeSubpath()
        return swelling
    }

    private var rootAngle: Double { frame.headAngle * 0.8 }

    /// Origin where the stem enters the goo, y down.
    private func rooted(_ context: GraphicsContext, _ draw: (GraphicsContext) -> Void) {
        context.at((frame.headTop + Vec(0, -5).rotated(by: rootAngle)).point, angle: rootAngle, draw)
    }

    /// The dimple the stem comes out of, and the wet lip around it.
    func shadeSprout(_ tones: SlimeTones, in context: GraphicsContext) {
        rooted(context) { context in
            context.glow(tones.deep.opacity(0.9), at: pt(1, 0.2), 9.5, 3.6, core: 0.3)
            context.glow(tones.light.opacity(0.9), at: pt(-7, 5.5), 9, 4.5)
            context.at(pt(-8, 4), angle: -0.4) { $0.glow(.white.opacity(0.95), at: .zero, 3.6, 1.5, core: 0.45) }
        }
    }

    func drawSprout(in context: GraphicsContext) {
        let sway = (angle * 1.2).clamped(to: -0.7...0.7) + 0.06 * sin(time * 1.9)
        rooted(context) { context in
            let top = Vec(2.5 + sway * 16, -17)
            drawStem(to: top, in: context)
            context.at(top.point, angle: sway) { context in
                drawLeaf(length: 26, angle: -0.60, flipped: true, in: context)
                drawLeaf(length: 32, angle: -0.38, flipped: false, in: context)
            }
        }
    }

    private func drawStem(to top: Vec, in context: GraphicsContext) {
        let green = Material.leaf, bend = Vec(0, -10)
        var left: [CGPoint] = [], right: [CGPoint] = []
        for step in 0...10 {
            let t = Double(step) / 10
            let spot = mix(bend * t, mix(bend, top, t), t), along = mix(bend, top - bend, t)
            let side = along.perpendicular / along.length * mix(3.5, 1.9, t)
            left.append((spot - side).point)
            right.append((spot + side).point)
        }
        var stem = Path(left + right.reversed(), closed: false)
        stem.addQuadCurve(to: left[0], control: pt(0, 3.6))
        context.fill(stem, green.gradient, from: pt(-5, -8), to: pt(6, -6))
        context.inside(stem) { context in
            context.glow(green.deep.opacity(0.7), at: top.point, 6, 4)
            if let tones { context.glow(tones.deep.opacity(0.35), at: pt(0, 3), 6, 5) }
        }
    }

    private func drawLeaf(length: Double, angle: Double, flipped: Bool, in context: GraphicsContext) {
        let green = Material.leaf, side = flipped ? -1.0 : 1.0
        func at(_ x: Double, _ y: Double) -> CGPoint {
            let spot = (Vec(x, y) * length).rotated(by: angle)
            return pt(spot.x * side, spot.y)
        }
        let tip = at(1.02, 0.05)
        var leaf = Path()
        leaf.move(to: at(0, 0))
        leaf.addCurve(to: tip, control1: at(0.02, -0.68), control2: at(0.74, -0.50))
        leaf.addCurve(to: at(0, 0), control1: at(0.76, 0.46), control2: at(0.20, 0.52))
        /// From the foot of the leaf to its tip, sagging as the blade is cupped.
        func rib(_ thickness: Double, back: (CGPoint, CGPoint)) -> Path {
            var path = Path()
            path.move(to: at(0, 0))
            path.addCurve(to: tip, control1: at(0.36, -0.15 - thickness), control2: at(0.72, -0.06 - thickness))
            path.addCurve(to: at(0, 0), control1: back.0, control2: back.1)
            return path
        }

        let box = leaf.boundingRect
        context.fill(leaf, with: .radialGradient(
            green.gradient, center: pt(box.minX + box.width * 0.36, box.minY + box.height * 0.2),
            startRadius: 0, endRadius: length * 1.1))
        context.inside(leaf) { context in
            // The near half dips into the crease and turns away from the light at its edge.
            context.fill(rib(0, back: (at(0.76, 0.46), at(0.20, 0.52))),
                         Gradient(colors: [green.deep.opacity(0.55), green.deep.opacity(0.12), green.deep.opacity(0.5)]),
                         from: at(0.5, -0.1), to: at(0.5, 0.36))
            context.fill(rib(0.055, back: (at(0.72, -0.06), at(0.36, -0.15))), with: .color(green.light.opacity(0.75)))
            context.glow(green.deep.opacity(0.6), at: at(0, 0), length * 0.36, length * 0.3)
            context.at(at(0.44, -0.29), angle: side * (angle - 0.05)) {
                $0.glow(.white.opacity(0.75), at: .zero, length * 0.24, length * 0.085, core: 0.3)
            }
        }
    }
}
