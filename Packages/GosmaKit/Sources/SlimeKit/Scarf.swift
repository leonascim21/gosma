import SwiftUI

/// A striped woollen scarf, knotted to one side.
extension NeckwearArt {
    private var wool: Material { .ruby }

    func drawScarf(in context: GraphicsContext, on body: Path?) {
        let band = band(at: -41, thickness: 14.5, growth: 3.5), knotTurn = front - mix(0.55, 0.1, melt)
        var knot = band.point(knotTurn, 0.5)
        let scale = squash
        knot.y = min(knot.y, floor - 11 * scale.y)
        // Long ends hang down; with the floor close they fan out, and beside a puddle they lie along it.
        let lie = max(melt, 0.7 * (1 - smoothstep(14...25, floor - knot.y)))
        let tails = [(0.4, 0.88), (-0.12, 1.0)].map { angle, length in
            let angle = angle - sway * 0.6, room = (floor - knot.y - 1 - 7.5 * abs(sin(angle))) / cos(angle)
            // One to each side, so they don't lie in a heap.
            return (mix(angle, angle > 0 ? 1.5 : -1.5, lie), mix(Vec(1, min(scale.y * length, room / 32)), Vec(0.6, 0.85 * length), lie))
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
                context.fill(band.strip(from: turn + 0.17, to: turn, -0.1...1.1, slant: mix(0.09, 0.03, melt)),
                             with: .color(Material.cream.base.mixed(with: Material.cream.deep, away).color))
            }
            context.shade(under: band.line(1), wool.deep.opacity(0.45), drop: .zero, width: 11)
            reflect(under: band.line(1), in: context)
        }
    }

    /// The end wound once over the scarf and tucked under: a plump loop, creased where it is pulled tight.
    private func drawKnot(in context: GraphicsContext) {
        var knot = Path()
        knot.move(to: pt(-7, -10.4))
        knot.addCurve(to: pt(7.5, -10.2), control1: pt(-3, -12.2), control2: pt(3.5, -12.2))
        knot.addCurve(to: pt(6.8, 8.8), control1: pt(13.5, -7), control2: pt(11, 5))
        knot.addCurve(to: pt(-6.8, 8.8), control1: pt(3.5, 11.6), control2: pt(-3.5, 11.6))
        knot.addCurve(to: pt(-7, -10.4), control1: pt(-11, 5), control2: pt(-13.5, -7))
        knot.closeSubpath()
        context.fill(knot, with: .radialGradient(wool.gradient, center: pt(-5, -6), startRadius: 0, endRadius: 22))
        context.inside(knot) { context in
            // Two folds, drawn together where the end is tucked in.
            for (top, bow, bottom) in [(pt(-3.5, -13), pt(-6.5, -1), pt(-2, 12)), (pt(4.5, -13), pt(6.5, -1), pt(2.8, 12))] {
                var fold = Path()
                fold.move(to: top)
                fold.addQuadCurve(to: bottom, control: bow)
                for (width, strength) in [(4.2, 0.22), (2.6, 0.3), (1.2, 0.45)] {
                    context.stroke(fold, with: .linearGradient(
                        Gradient(colors: [wool.deep.opacity(strength * 0.35), wool.deep.opacity(strength)]), startPoint: top, endPoint: bottom
                    ), lineWidth: width)
                }
            }
            context.shade(under: Path([pt(-7, 12), pt(8, 12)], closed: false), wool.deep.opacity(0.5), drop: .zero, width: 9, steps: 6)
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
        for index in 0..<5 {
            let x = -6 + 3 * Double(index)
            context.line(Path([pt(x, 25), pt(x * 1.06, 30.7)], closed: false), wool.deep.mixed(with: wool.base, 0.35).color, 2.4)
        }
        context.fill(tail, Gradient(colors: [wool.deep.color, wool.base.color, wool.base.color]), from: pt(0, 3), to: pt(0, 27))
        context.inside(tail) { context in
            context.fill(Path(CGRect(x: -10, y: 17, width: 20, height: 5)), with: .color(Material.cream.base.color))
            context.fill(tail, Gradient(colors: [.white.opacity(0.07), .white.opacity(0), wool.deep.opacity(0.3)]), from: pt(-8, 0), to: pt(8, 0))
        }
    }
}
