import SwiftUI

/// A plump satin bow on a slim collar.
extension NeckwearArt {
    private var satin: Material { .ocean }

    func drawBowtie(in context: GraphicsContext, on body: Path?) {
        let band = band(at: -40, thickness: 7, growth: 1.2, gap: 9)
        let scale = squash, reach = 12.5 * scale.y
        var center = band.point(front, 0.5)
        center.y = min(center.y, floor + melt - reach)
        let angle = sway * 0.35 + mix(frame.tilt * 0.5, -0.06, melt)
        var bow = wing(-1)
        bow.addPath(wing(1))
        bow = bow.applying(CGAffineTransform(translationX: center.x, y: center.y).rotated(by: angle).scaledBy(x: scale.x, y: scale.y))
        onGoo(context, body) { context, tones in
            context.shade(under: band.line(1), tones.deep.opacity(0.7), drop: Vec(1, 2.5), width: 10)
            context.shade(under: bow, tones.deep.opacity(0.6), drop: Vec(1.5, 3), width: 9)
        }
        drawCollar(band, satin, under: bow, in: context)
        context.at(center.point, angle: angle, scale: scale) { context in
            for side in [-1.0, 1.0] { drawWing(side, in: context) }
            drawKnot(in: context)
        }
    }

    /// One puffed-out loop, gathered at the knot.
    private func wing(_ side: Double) -> Path {
        func at(_ x: Double, _ y: Double) -> CGPoint { pt(x * side, y) }
        var wing = Path()
        wing.move(to: at(1, -3.4))
        wing.addCurve(to: at(16.5, -12.6), control1: at(5, -4.2), control2: at(9.5, -11.4))
        wing.addCurve(to: at(25.6, -5), control1: at(22.4, -13.6), control2: at(26.2, -10.4))
        wing.addCurve(to: at(25.6, 5), control1: at(25.2, -1.6), control2: at(25.2, 1.6))
        wing.addCurve(to: at(16.5, 12.6), control1: at(26.2, 10.4), control2: at(22.4, 13.6))
        wing.addCurve(to: at(1, 3.4), control1: at(9.5, 11.4), control2: at(5, 4.2))
        wing.closeSubpath()
        return wing
    }

    private func drawWing(_ side: Double, in context: GraphicsContext) {
        let wing = wing(side)
        context.fill(wing, satin.gradient, from: pt(side * 13 - 6, -15), to: pt(side * 13 + 4, 15))
        context.inside(wing) { context in
            // Light catches the swell; folds run out from the knot and fade.
            context.at(pt(side * 16, -7.5), angle: side * -0.2) { $0.glow(satin.light.opacity(0.95), at: .zero, 9.5, 5, core: 0.1) }
            for spot in [pt(12.8, -6.6), pt(21.4, -6.4), pt(17.6, 0.4), pt(13, 7), pt(21.6, 7)] {
                context.fill(Path(ellipseAt: pt(spot.x * side, spot.y), 1.8, 1.8), with: .color(.white.opacity(spot.y > 5 ? 0.8 : 0.95)))
            }
            context.glow(satin.deep.opacity(0.9), at: pt(side * 3, 0.5), 9.5, 8.5, core: 0.25)
            for end in [pt(13.5, -3.2), pt(13.5, 4)] {
                var fold = Path()
                fold.move(to: pt(side * 4, end.y * 0.3))
                fold.addQuadCurve(to: pt(side * end.x, end.y), control: pt(side * 9, end.y * 0.4))
                context.stroke(fold, with: .linearGradient(
                    Gradient(colors: [satin.deep.color, satin.deep.opacity(0)]), startPoint: pt(side * 5, 0), endPoint: pt(side * 13.5, 0)
                ), style: StrokeStyle(lineWidth: 1.8, lineCap: .round))
            }
            context.shade(under: wing, satin.deep.opacity(0.4), drop: Vec(-0.8, -1.2), width: 5, steps: 6)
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
