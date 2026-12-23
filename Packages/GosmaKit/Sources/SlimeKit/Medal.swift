import SwiftUI

/// A gold medal on a ribbon that goes around the neck and comes together above it.
extension NeckwearArt {
    private var gold: Material { .gold }
    private var ribbon: Material { .ocean }

    func drawMedal(in context: GraphicsContext, on body: Path?) {
        let radius = 11.0, drop = Vec(0, radius + 2.5)
        // Tipped over onto the floor beside a puddle, seen flatter.
        let turn = mix(sway * 0.6 + frame.tilt * 0.5, -1.35, melt), scale = Vec(1, mix(1, 0.62, melt)) * mix(1, 0.92, melt)
        // Only the point of the V hangs near the mouth, so the rest may stay up.
        var band = band(at: -48.5, thickness: 7.5, growth: 0.9, gap: mix(-14, 3, melt))
        band.front = front
        // It hangs low, and its weight pulls the ribbon into a V.
        let reach = ((drop.rotated(by: turn).y + radius + 2) * scale.y), lowest = floor + mix(-1.5, 2, melt) - reach
        band.pull = max(min(lowest - band.point(front, 0.7).y, 24), (chin + 1.5 - band.point(front, 0).y) * (1 - melt), 0)
        var hook = band.point(front, 0.7)
        hook.y = min(hook.y, lowest)

        onGoo(context, body) { context, tones in
            context.shade(under: band.line(1), tones.deep.opacity(0.6), drop: Vec(1, 2), width: 8)
            context.at(hook.point, scale: scale) {
                $0.shade(under: Path(ellipseAt: drop.rotated(by: turn).point, radius, radius), tones.deep.opacity(0.65), drop: Vec(2, 2.5), width: 9)
            }
        }
        if tones == nil { drawInside(of: band, ribbon, in: context) }
        drawRibbon(band, in: context)
        context.at(hook.point, scale: scale) { context in
            context.at(.zero, angle: turn) { context in
                context.stroke(Path(ellipseAt: pt(0, 1), 3.4, 3.4), with: .linearGradient(
                    gold.gradient, startPoint: pt(-3, -3), endPoint: pt(3, 4)), lineWidth: 2)
            }
            context.at(drop.rotated(by: turn).point) { drawDisc(radius, turn: turn, in: $0) }
        }
    }

    private func drawRibbon(_ band: Band, in context: GraphicsContext) {
        let cream = Material.cream, dusk = Tone(0.68, 0.74, 0.93).color
        context.inside(band.outline()) { context in
            // The far strap first; the near one crosses over it above the medal.
            for (start, end) in [(front, 0), (.pi, front)] {
                let strap = band.strip(from: start, to: end)
                context.fill(strap, with: .color(ribbon.base.color))
                context.roundOff(strap, around: band.upper, ribbon)
                context.fill(band.strip(from: start, to: end, 0.32...0.68), with: .linearGradient(Gradient(stops: [
                    .init(color: dusk, location: 0), .init(color: cream.light.color, location: 0.25),
                    .init(color: cream.light.color, location: 0.6), .init(color: dusk, location: 1),
                ]), startPoint: band.upper.left.point, endPoint: band.upper.right.point))
                guard end == 0 else { continue }
                context.inside(strap) {
                    $0.shade(under: Path([band.point(front, 0).point, band.point(front, 1).point], closed: false),
                             ribbon.deep.opacity(0.5), drop: .zero, width: 11)
                }
            }
            context.shade(under: band.line(1), ribbon.deep.opacity(0.6), drop: .zero, width: 3.5, steps: 4)
        }
    }

    /// `turn` rolls the star; the light on the gold stays where it is.
    private func drawDisc(_ radius: Double, turn: Double, in context: GraphicsContext) {
        let face = Path(ellipseAt: .zero, radius, radius)
        func lit(_ colors: [Color], _ reach: Double) -> GraphicsContext.Shading {
            .linearGradient(Gradient(colors: colors), startPoint: pt(-reach * 0.6, -reach * 0.8), endPoint: pt(reach * 0.6, reach * 0.8))
        }
        // Its edge, then a raised rim around a dished face.
        let edge = Path(ellipseAt: pt(0.6, 1.8), radius, radius)
        context.fill(edge, with: .color(gold.deep.mixed(with: Tone(0.6, 0.25, 0.05), 0.35).color))
        context.inside(edge) { reflect(under: edge, in: $0, width: 3) }
        context.fill(face, with: lit([gold.light.color, gold.base.color, gold.deep.color], radius))
        let dish = Path(ellipseAt: .zero, radius - 2.6, radius - 2.6)
        context.fill(dish, with: lit([gold.deep.color, gold.base.color, gold.light.color], radius))
        context.fill(Path(ellipseAt: pt(0.3, 0.5), radius - 3.5, radius - 3.5), with: lit([gold.light.mixed(with: gold.base, 0.4).color, gold.base.color], radius))
        context.fill(.star(at: pt(0.5, 1.1), 7.2, inner: 0.52, turn: turn), with: .color(gold.deep.opacity(0.75)))
        context.fill(.star(at: pt(0, 0.3), 7.2, inner: 0.52, turn: turn), with: lit([.white, gold.light.color], 6))
    }
}
