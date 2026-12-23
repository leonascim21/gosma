import SwiftUI

/// A plump satin bow on a slim collar.
extension NeckwearArt {
    private var satin: Material { .ocean }

    func drawBowtie(in context: GraphicsContext, on body: Path?) {
        let band = band(at: -40, thickness: 7, growth: 1.2, gap: 6)
        let scale = squash, reach = 12.5 * scale.y
        var center = band.point(front, 0.5)
        center.y = min(center.y, floor + melt - reach)
        let angle = sway * 0.35 + mix(frame.tilt * 0.5, -0.06, melt)
        onGoo(context, body) { context, tones in
            context.shade(under: band.line(1), tones.deep.opacity(0.7), drop: Vec(1, 2.5), width: 10)
            context.at(center.point, angle: angle, scale: scale) { context in
                for side in [-1.0, 1.0] { context.shade(under: wing(side), tones.deep.opacity(0.6), drop: Vec(1.5, 3), width: 9) }
            }
        }
        let placed = CGAffineTransform(translationX: center.x, y: center.y).rotated(by: angle).scaledBy(x: scale.x, y: scale.y)
        var bow = wing(-1)
        bow.addPath(wing(1))
        drawCollar(band, satin, under: bow.applying(placed), in: context)
        context.at(center.point, angle: angle, scale: scale) { context in
            for side in [-1.0, 1.0] { drawWing(side, in: context) }
            drawKnot(in: context)
        }
    }

    /// One puffed-out loop, gathered at the knot.
    private func wing(_ side: Double) -> Path {
        func at(_ x: Double, _ y: Double) -> CGPoint { pt(x * side, y) }
        var wing = Path()
        wing.move(to: at(1, -3.5))
        wing.addCurve(to: at(17, -12.5), control1: at(6, -4.5), control2: at(10, -12))
        wing.addCurve(to: at(25, -6.5), control1: at(22, -12.8), control2: at(25.6, -11))
        wing.addCurve(to: at(25, 6.5), control1: at(24.4, -2), control2: at(24.4, 2))
        wing.addCurve(to: at(17, 12.5), control1: at(25.6, 11), control2: at(22, 12.8))
        wing.addCurve(to: at(1, 3.5), control1: at(10, 12), control2: at(6, 4.5))
        wing.closeSubpath()
        return wing
    }

    private func drawWing(_ side: Double, in context: GraphicsContext) {
        let wing = wing(side)
        context.fill(wing, satin.gradient, from: pt(side * 13 - 5, -15), to: pt(side * 13 + 4, 14))
        context.inside(wing) { context in
            // Light catches the swell; folds run out from the knot and fade.
            context.at(pt(side * 15, -8.6), angle: side * -0.3) { $0.glow(satin.light.opacity(0.95), at: .zero, 9.5, 3.8, core: 0.15) }
            for spot in [pt(13.2, -7.4), pt(13.6, 7), pt(17.2, 0), pt(21.3, -6.6), pt(21.6, 6)] {
                context.fill(Path(ellipseAt: pt(spot.x * side, spot.y), 1.7, 1.7), with: .color(.white.opacity(0.95)))
            }
            for (y, end) in [(-1.8, pt(18, -3.6)), (1.4, pt(17, 3.8))] {
                var fold = Path()
                fold.move(to: pt(side * 3, y - 0.9))
                fold.addQuadCurve(to: pt(side * end.x, end.y), control: pt(side * 10, y))
                fold.addQuadCurve(to: pt(side * 3, y + 1.3), control: pt(side * 9, y + 2.4))
                context.fill(fold, with: .color(satin.deep.opacity(0.6)))
            }
            context.glow(satin.deep.opacity(0.85), at: pt(side * 4, 0.5), 10, 9, core: 0.3)
            context.shade(under: wing, satin.deep.opacity(0.35), drop: Vec(-0.7, -1), width: 4, steps: 5)
            reflect(under: Path([pt(side * 10, 11), pt(side * 24, 12)], closed: false), in: context, width: 6)
        }
    }

    private func drawKnot(in context: GraphicsContext) {
        var knot = Path()
        knot.move(to: pt(-4.6, -5.5))
        knot.addQuadCurve(to: pt(4.6, -5.5), control: pt(0, -8.2))
        knot.addQuadCurve(to: pt(4.6, 5.5), control: pt(7, 0))
        knot.addQuadCurve(to: pt(-4.6, 5.5), control: pt(0, 8.2))
        knot.addQuadCurve(to: pt(-4.6, -5.5), control: pt(-7, 0))
        knot.closeSubpath()
        context.fill(knot, with: .radialGradient(satin.gradient, center: pt(-2, -3), startRadius: 0, endRadius: 13))
        context.inside(knot) { context in
            for x in [-1.8, 2.2] {
                var fold = Path()
                fold.move(to: pt(x, -7))
                fold.addQuadCurve(to: pt(x, 7), control: pt(x * 1.9, 0))
                context.line(fold, satin.deep.opacity(0.35), 1.1)
            }
        }
    }
}
