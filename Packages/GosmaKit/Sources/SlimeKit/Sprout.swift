import SwiftUI

/// A seedling rooted in the goo, which swells up around its foot. It never leaves the head.
extension HatArt {
    func drawSprout(in context: GraphicsContext) {
        let sway = (angle * 1.2).clamped(to: -0.7...0.7) + 0.06 * sin(time * 1.9)
        if let tones {
            var body = Path(smoothlyClosing: frame.outline)
            body.addPath(swelling)
            context.inside(body) { context in
                rooted(context) { $0.glow(goo(tones).color, at: pt(0, -1), 21, 12, core: 0.45) }
            }
        }
        rooted(context) { context in
            if let tones { context.glow(tones.deep.color, at: pt(0, -6), 7, 2.6, core: 0.4) }
            let top = Vec(sway * 16, -21)
            drawStem(Vec(0, -2), Vec(-3, -13), top, in: context)
            context.at(top.point, angle: sway) { context in
                drawLeaf(length: 25, angle: -0.62, flipped: true, in: context)
                drawLeaf(length: 31, angle: -0.40, flipped: false, in: context)
            }
        }
        if let tones { drawLip(tones, in: context) }
    }

    /// The part of the swelling that rises above the head, matched to the goo along its top.
    func drawSwelling(in context: GraphicsContext) {
        if let tones { context.fill(swelling, with: .color(goo(tones).color)) }
    }

    /// Origin where the head tops out, y down.
    private func rooted(_ context: GraphicsContext, _ draw: (GraphicsContext) -> Void) {
        context.at(frame.headTop.point, angle: frame.headAngle * 0.8, draw)
    }

    private func goo(_ tones: SlimeTones) -> Tone { tones.light.mixed(with: tones.base, 0.55).mixed(with: tones.deep, 0.14) }

    /// Leaves the outline of the head smoothly on both sides and rises to the foot of the stem.
    private var swelling: Path {
        let outline = frame.outline, count = outline.count
        let left = outline[count - 2], right = outline[2]
        let up = Vec(0, -1).rotated(by: frame.headAngle * 0.8), across = up.perpendicular * 5, crest = frame.headTop + up * 7.5
        var swelling = Path()
        swelling.move(to: left.point)
        swelling.addCurve(to: (crest - across).point, control1: mix(left, outline[count - 1], 0.8).point, control2: (crest - across * 2.2 - up).point)
        swelling.addQuadCurve(to: (crest + across).point, control: (crest + up * 1.4).point)
        swelling.addCurve(to: right.point, control1: (crest + across * 2.2 - up).point, control2: mix(right, outline[1], 0.8).point)
        swelling.addLine(to: (frame.headTop - up * 12).point)
        swelling.closeSubpath()
        return swelling
    }

    /// The near edge of the hole the stem comes out of, and the light on it.
    private func drawLip(_ tones: SlimeTones, in context: GraphicsContext) {
        context.inside(swelling) { context in
            rooted(context) { context in
                var lip = Path()
                lip.move(to: pt(-6.5, -6.6))
                lip.addQuadCurve(to: pt(6.5, -6.6), control: pt(0, -2.6))
                lip.addCurve(to: pt(-6.5, -6.6), control1: pt(6, 2.5), control2: pt(-6, 2.5))
                context.fill(lip, with: .color(goo(tones).color))
                context.glow(tones.deep.opacity(0.4), at: pt(12, -2), 11, 9)
                context.glow(tones.light.color, at: pt(-7, -3), 9, 5)
            }
        }
        rooted(context) { context in
            var shine = Path()
            shine.move(to: pt(-10, -2))
            shine.addQuadCurve(to: pt(-4.5, -3.6), control: pt(-7.5, -4))
            context.line(shine, .white.opacity(0.85), 1.9)
        }
    }

    private func drawStem(_ foot: Vec, _ bend: Vec, _ top: Vec, in context: GraphicsContext) {
        let green = Material.leaf
        var left: [CGPoint] = [], right: [CGPoint] = []
        for step in 0...10 {
            let t = Double(step) / 10
            let spot = mix(mix(foot, bend, t), mix(bend, top, t), t), along = mix(bend - foot, top - bend, t)
            let side = along.perpendicular / along.length * mix(3.3, 2.3, t)
            left.append((spot - side).point)
            right.append((spot + side).point)
        }
        var stem = Path(left + right.reversed(), closed: false)
        stem.addQuadCurve(to: left[0], control: (foot + Vec(0, 3.5)).point)
        context.fill(stem, green.gradient, from: pt(-6, -12), to: pt(3.5, -10))
    }

    private func drawLeaf(length: Double, angle: Double, flipped: Bool, in context: GraphicsContext) {
        let green = Material.leaf, side = flipped ? -1.0 : 1.0
        func at(_ x: Double, _ y: Double) -> CGPoint {
            let spot = (Vec(x, y) * length).rotated(by: angle)
            return pt(spot.x * side, spot.y)
        }
        func rib(_ path: inout Path) { path.addCurve(to: at(0, 0), control1: at(0.75, -0.02), control2: at(0.4, -0.14)) }
        var leaf = Path()
        leaf.move(to: at(0, 0))
        leaf.addCurve(to: at(1, 0.06), control1: at(0.10, -0.60), control2: at(0.82, -0.62))
        leaf.addCurve(to: at(0, 0), control1: at(0.86, 0.46), control2: at(0.24, 0.48))
        var near = Path()
        near.move(to: at(0, 0))
        near.addCurve(to: at(1, 0.06), control1: at(0.24, 0.48), control2: at(0.86, 0.46))
        rib(&near)

        let box = leaf.boundingRect
        context.fill(leaf, with: .radialGradient(
            green.gradient, center: pt(box.minX + box.width * 0.36, box.minY + box.height * 0.2),
            startRadius: 0, endRadius: length * 1.05))
        context.inside(leaf) { context in
            // The blade is cupped: it dips into the crease, and its near half turns away from the light.
            context.fill(near, Gradient(colors: [green.deep.opacity(0.6), green.deep.opacity(0.05), green.deep.opacity(0.5)]),
                         from: at(0.5, -0.1), to: at(0.6, 0.38))
            var crease = Path()
            crease.move(to: at(0.94, 0.05))
            rib(&crease)
            context.line(crease.offsetBy(dx: 0, dy: -0.7), green.light.opacity(0.85), 1.3)
            context.glow(green.deep.opacity(0.6), at: at(0, 0), length * 0.36, length * 0.3)
            context.at(at(0.46, -0.27), angle: side * (angle - 0.05)) {
                $0.glow(.white.opacity(0.75), at: .zero, length * 0.24, length * 0.085, core: 0.3)
            }
        }
    }
}
