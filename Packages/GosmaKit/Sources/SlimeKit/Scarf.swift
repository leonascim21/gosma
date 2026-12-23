import SwiftUI

/// A striped woollen scarf, knotted to one side.
extension NeckwearArt {
    private var wool: Material { .ruby }

    func drawScarf(in context: GraphicsContext, on body: Path?) {
        let band = band(at: -41, thickness: 14.5, growth: 3.5), knotTurn = front - mix(0.55, 0.1, melt)
        var knot = band.point(knotTurn, 0.5)
        let scale = squash
        knot.y = min(knot.y, floor - 11 * scale.y)
        // Long ends hang down; on a puddle they lie along the floor.
        let tails = [(0.4, 0.88), (-0.12, 1.0)].map { angle, length in
            let angle = angle - sway * 0.6, room = (floor - knot.y - 1 - 7.5 * abs(sin(angle))) / cos(angle)
            return (mix(angle, -1.6 - angle * 0.5, melt), mix(Vec(1, min(scale.y * length, room / 32)), Vec(0.62, 0.9 * length), melt))
        }

        onGoo(context, body) { context, tones in
            context.shade(under: band.line(1), tones.deep.opacity(0.75))
            for (angle, scale) in tails {
                context.at(knot.point, angle: angle, scale: scale) { $0.shade(under: tail, tones.deep.opacity(0.45), width: 9) }
            }
        }
        if tones == nil { drawInside(of: band, wool, in: context) }
        let wrap = Path(wrapping: band.upper, band.lower, bulge: 4)
        drawWrap(band, wrap, in: context)
        context.inside(wrap) { $0.glow(wool.deep.opacity(0.45), at: pt(knot.x + 1, knot.y + 1), 15, 13 * scale.y, core: 0.4) }
        for (angle, scale) in tails { context.at(knot.point, angle: angle, scale: scale, drawTail) }
        context.at(knot.point, angle: -0.12 - sway * 0.3, scale: scale, drawKnot)
    }

    private func drawWrap(_ band: Band, _ wrap: Path, in context: GraphicsContext) {
        context.fillBand(wrap, band.upper, band.lower, wool)
        context.inside(wrap) { context in
            context.roundOff(wrap, around: band.lower.grown(4), wool)
            for index in 0..<7 {
                let turn = (Double(index) + 0.35) / 7 * .pi
                // Shaded with its own warm shadow: red over cream would only look faded.
                let away = pow(abs(cos(turn + 0.13)), 3) * (turn < .pi / 2 ? 0.95 : 0.6)
                context.fill(band.strip(from: turn + 0.17, to: turn, slant: 0.1),
                             with: .color(Material.cream.base.mixed(with: Material.cream.deep, away).color))
            }
            context.shade(under: band.line(1), wool.deep.opacity(0.4), drop: .zero, width: 9, steps: 6)
            // Two soft folds, following the body around.
            for (height, strength) in [(0.36, 0.3), (0.7, 0.4)] {
                func crease(_ color: Color, _ drop: Double) {
                    let fade = Gradient(stops: [.init(color: .clear, location: 0.03), .init(color: color, location: 0.2),
                                                .init(color: color, location: 0.8), .init(color: .clear, location: 0.97)])
                    context.stroke(band.line(height).offsetBy(dx: 0, dy: drop), with: .linearGradient(
                        fade, startPoint: band.upper.left.point, endPoint: band.upper.right.point), lineWidth: 1.6)
                }
                crease(wool.deep.opacity(strength), 0)
                crease(.white.opacity(0.22), 1.6)
            }
            reflect(under: band.line(1), in: context)
        }
    }

    /// The end wound once over the scarf and tucked under: a plump loop, creased where it is pulled tight.
    private func drawKnot(in context: GraphicsContext) {
        var knot = Path()
        knot.move(to: pt(-6, -11.5))
        knot.addCurve(to: pt(8.5, -10), control1: pt(-1, -13.5), control2: pt(5, -13))
        knot.addCurve(to: pt(6.5, 9.5), control1: pt(11.5, -4), control2: pt(10.5, 5))
        knot.addCurve(to: pt(-6, 9.5), control1: pt(3, 12), control2: pt(-3, 12))
        knot.addCurve(to: pt(-6, -11.5), control1: pt(-11, 4), control2: pt(-10.5, -6))
        knot.closeSubpath()
        context.fill(knot, wool.gradient, from: pt(-11, -9), to: pt(12, 9))
        context.inside(knot) { context in
            var stripe = Path()
            stripe.move(to: pt(-2.5, -14))
            stripe.addQuadCurve(to: pt(-1.5, 13), control: pt(2, 0))
            stripe.addLine(to: pt(2, 13))
            stripe.addQuadCurve(to: pt(4, -14), control: pt(7.5, 0))
            context.fill(stripe, with: .color(Material.cream.base.color))
            context.shade(under: Path([pt(-7, 12), pt(8, 12)], closed: false), wool.deep.opacity(0.55), drop: .zero, width: 11, steps: 7)
            // Creases gather underneath, where it is tucked in.
            for (root, tip, shade) in [(-4.2, pt(-7, -5), wool.deep), (5.4, pt(8.2, -6), wool.deep), (1.4, pt(3, -2), Material.cream.deep)] {
                var crease = Path()
                crease.move(to: tip)
                crease.addQuadCurve(to: pt(root - 1.5, 13), control: pt(tip.x - 0.4, 5))
                crease.addLine(to: pt(root + 1.3, 13))
                crease.addQuadCurve(to: tip, control: pt(tip.x + 0.9, 6))
                context.fill(crease, with: .color(shade.opacity(0.6)))
            }
        }
    }

    /// One end of the scarf, hanging from the knot at the origin.
    private var tail: Path {
        var tail = Path()
        tail.move(to: pt(-5, 2))
        tail.addQuadCurve(to: pt(-7.5, 27), control: pt(-7.5, 14))
        tail.addQuadCurve(to: pt(7.5, 27), control: pt(0, 28.5))
        tail.addQuadCurve(to: pt(5, 2), control: pt(7.5, 14))
        tail.closeSubpath()
        return tail
    }

    private func drawTail(in context: GraphicsContext) {
        for index in 0..<6 {
            let x = -6.2 + 12.4 * Double(index) / 5
            context.line(Path([pt(x, 25), pt(x * 1.06, 31)], closed: false), wool.deep.mixed(with: wool.base, 0.35).color, 2)
        }
        context.fill(tail, Gradient(colors: [wool.deep.color, wool.base.color, wool.base.color]), from: pt(0, 3), to: pt(0, 27))
        context.inside(tail) { context in
            context.fill(Path(CGRect(x: -10, y: 17, width: 20, height: 5)), with: .color(Material.cream.base.color))
            context.fill(tail, Gradient(colors: [.white.opacity(0.18), .clear, wool.deep.opacity(0.4)]), from: pt(-8, 0), to: pt(8, 0))
        }
    }
}
