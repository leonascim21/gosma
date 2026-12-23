import SwiftUI

/// A plump ring of gold around the top of the head, which shows inside it.
extension HatArt {
    var crownBand: (upper: Ring, lower: Ring) {
        // It would sink too far down a head stretched thin.
        let half = mix(32, 41, room * smoothstep(0.55...0.85, frame.stretchX))
        let lower = frame.seat(halfWidth: half).grown(2, drop: 2)
        return (lower.grown(0.5, drop: -11), lower)
    }

    private static let crownPoints = 5

    /// The wall seen at `turn`: tall at the points, low and round between them.
    private func crownEdge(_ turn: Double, on ring: Ring) -> Vec {
        let step = 2 * .pi / Double(Self.crownPoints)
        let near = 1 - abs(((turn - .pi / 2) / step).remainder(dividingBy: 1)) * 2
        let height = 2 + 21 * (pow(near, 1.4) + smoothstep(0...1, near)) / 2
        return ring.grown(height * 0.2, drop: -height).point(turn)
    }

    private func crownEdge(from start: Double, to end: Double, on ring: Ring) -> [CGPoint] {
        (0...70).map { crownEdge(mix(start, end, Double($0) / 70), on: ring).point }
    }

    private func drawCrownTips(on ring: Ring, front: Bool, in context: GraphicsContext) {
        for index in 0..<Self.crownPoints {
            let turn = .pi / 2 + Double(index) * 2 * .pi / Double(Self.crownPoints)
            guard (sin(turn) > 0) == front else { continue }
            context.ball((crownEdge(turn, on: ring) + Vec(0, -0.5)).point, 5.2, .gold)
        }
    }

    /// The band presses on the goo below it, and the walls keep the light off the head inside.
    func drawCrownContact(_ shade: Color, in context: GraphicsContext) {
        context.shade(under: Path(crownBand.lower.front, closed: false), shade)
        context.shade(under: Path(crownEdge(from: .pi, to: 0, on: crownBand.upper), closed: false), shade, drop: .zero, width: 16)
    }

    func drawCrownBack(in context: GraphicsContext) {
        let (upper, lower) = crownBand, gold = Material.gold
        // Closed along the front, so no light falls through when nobody wears it.
        let wall = Path(crownEdge(from: .pi, to: 2 * .pi, on: upper) + lower.front.reversed())
        context.fill(wall, Gradient(colors: [gold.deep.mixed(with: gold.base, 0.15).color, gold.deep.mixed(with: gold.base, 0.6).color]),
                     from: upper.left.point, to: upper.right.point)
        let foot = lower.point(1.5 * .pi)
        context.fill(wall, Gradient(colors: [Material.cocoa.base.opacity(0.45), Material.cocoa.base.opacity(0)]),
                     from: foot.point, to: (foot + (upper.center - lower.center) * 2.2).point)
        context.inside(wall) {
            $0.shade(under: Path(crownEdge(from: .pi, to: 2 * .pi, on: upper), closed: false), gold.light.opacity(0.7), drop: .zero, width: 4)
        }
        drawCrownTips(on: upper, front: false, in: context)
    }

    func drawCrown(in context: GraphicsContext) {
        let (upper, lower) = crownBand, gold = Material.gold
        let edge = crownEdge(from: .pi, to: 0, on: upper)
        let wall = Path(edge + lower.front.reversed())
        context.fill(wall, Gradient(colors: [gold.base.color, gold.light.color, gold.base.color, gold.deep.mixed(with: gold.base, 0.4).color]),
                     from: upper.left.point, to: upper.right.point)
        context.inside(wall) { context in
            context.shade(under: Path(edge, closed: false), gold.light.opacity(0.9), drop: Vec(0.5, 1), width: 5)
            context.shade(under: Path(upper.front, closed: false), gold.deep.opacity(0.7), drop: Vec(0, -1), width: 10)
        }
        drawCrownTips(on: upper, front: true, in: context)

        let band = Path(wrapping: upper, lower, bulge: 1.5)
        context.fillBand(band, upper, lower, .gold)
        context.inside(band) { context in
            context.roundOff(band, around: lower.grown(3), .gold)
            if let tones { context.shade(under: Path(lower.front, closed: false), tones.base.opacity(0.4), drop: Vec(0, 1), width: 7) }
        }
        for (index, gem) in [Material.ocean, .ruby, .ocean].enumerated() {
            let turn = .pi / 2 + Double(1 - index) * 0.72
            let center = mix(upper.point(turn), lower.point(turn), 0.44)
            context.at(center.point, angle: upper.angle + cos(turn) * -0.2, scale: Vec(sin(turn), 1)) { context in
                context.fill(Path(ellipseAt: pt(0, 0.6), 5.2, 5), with: .color(gold.deep.opacity(0.6)))
                context.ball(.zero, 4.4, gem)
            }
        }
    }
}
