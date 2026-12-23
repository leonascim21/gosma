import SwiftUI

/// A round golden bell on a red leather collar.
extension NeckwearArt {
    private var gold: Material { .gold }

    func drawBell(in context: GraphicsContext, on body: Path?) {
        let radius = 10.5, drop = Vec(0, radius + 1.5), size = mix(1, 0.82, melt)
        // It swings from the collar, and rolls onto its side beside a puddle.
        let turn = mix(sway * 1.1 + frame.tilt * 0.5, -1.45, melt)
        let band = band(at: -41, thickness: 8, growth: 1.6)
        var hook = band.point(front, 0.7)
        hook.y = min(hook.y, floor + melt - (drop.rotated(by: turn).y + radius) * size)

        onGoo(context, body) { context, tones in
            context.shade(under: band.line(1), tones.deep.opacity(0.7), drop: Vec(1, 2.5), width: 10)
            context.at(hook.point, angle: turn, scale: Vec(size, size)) {
                $0.shade(under: Path(ellipseAt: drop.point, radius, radius), tones.deep.opacity(0.65), drop: Vec(2, 3).rotated(by: -turn), width: 9)
            }
        }
        let center = (hook + drop.rotated(by: turn) * size).point
        drawCollar(band, .ruby, under: Path(ellipseAt: center, radius * size, radius * size), in: context)
        context.at(hook.point, angle: turn, scale: Vec(size, size)) { context in
            context.stroke(Path(ellipseAt: .zero, 3.2, 3.2), with: .linearGradient(
                gold.gradient, startPoint: pt(-3, -3), endPoint: pt(3, 4)), lineWidth: 2)
            context.at(drop.point) { drawBall(radius, light: Vec(-3.6, -4.8).rotated(by: -turn), in: $0) }
        }
    }

    private func drawBall(_ radius: Double, light: Vec, in context: GraphicsContext) {
        let ball = Path(ellipseAt: .zero, radius, radius), dark = Material.cocoa.deep
        context.fill(ball, with: .radialGradient(gold.gradient, center: light.point, startRadius: 0, endRadius: radius * 1.6))
        context.inside(ball) { context in
            reflect(under: Path([pt(-9, 9), pt(0, 12), pt(9, 9)], closed: false), in: context, width: 7)
            // The slit, then the seam where the two halves meet, both on the round of the ball.
            context.fill(Path(ellipseAt: pt(0, 6), 2, 1.8), with: .color(dark.color))
            context.line(Path([pt(0, 6), pt(0, 12)], closed: false), dark.color, 1.7)
            var seam = Path()
            seam.move(to: pt(-11, -2.2))
            seam.addQuadCurve(to: pt(11, -2.2), control: pt(0, 3.6))
            context.line(seam.offsetBy(dx: 0, dy: 1.3), gold.deep.color, 1.8)
            context.line(seam, gold.light.color, 1.3)
            context.at(light.point, angle: atan2(light.y, light.x) + .pi / 2) { $0.glow(.white.opacity(0.95), at: .zero, 3.6, 2.3, core: 0.4) }
        }
    }
}
