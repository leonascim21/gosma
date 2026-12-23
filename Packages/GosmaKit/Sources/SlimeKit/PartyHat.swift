import SwiftUI

/// A paper cone put on at a jaunty angle, its rolled rim resting on the head all the way round.
extension HatArt {
    private static let rimWidth = 6.0

    /// The middle of the rim. Lower on one side than on the other, yet touching the goo on both.
    private var partyRim: Ring {
        let high = frame.seat(halfWidth: 27), low = frame.seat(halfWidth: 37)
        // Down the steep side of a stretched head it would tip over.
        let drop = max((low.center - high.center).length, 0.001)
        return Ring(left: high.left, right: frame.seat(halfWidth: mix(27, 37, min(1, 9 / drop))).right)
    }

    var partyEdge: Ring { partyRim.grown(0, drop: Self.rimWidth / 2) }

    private func drawPartyRim(front: Bool = false, in context: GraphicsContext) {
        let rim = partyRim, gold = Material.gold, width = Self.rimWidth
        // Its ends overlap, so no joint shows.
        let roll = Path(rim.arc(from: 0, to: 2.1 * .pi, steps: 50), closed: false)
        context.inside((front ? Path(rim.front, closed: false) : roll).strokedPath(StrokeStyle(lineWidth: width, lineJoin: .round))) { context in
            context.stroke(roll, with: .linearGradient(
                Gradient(colors: [gold.base.color, gold.base.color, gold.deep.mixed(with: gold.base, 0.3).color]),
                startPoint: rim.left.point, endPoint: rim.right.point), lineWidth: width + 2)
            context.shade(under: roll, gold.light.opacity(0.9), drop: Vec(-0.4, -1.1), width: 4)
            guard front else { return }
            let under = Path(rim.arc(from: .pi - 0.3, to: 0.3), closed: false)
            context.shade(under: under, gold.deep.opacity(0.55), drop: Vec(0.3, width / 2 + 0.7), width: 4)
            if let tones { context.shade(under: under, tones.base.opacity(0.4), drop: Vec(0, width / 2 + 1.2), width: 4) }
        }
    }

    func drawPartyHat(in context: GraphicsContext) {
        // As wide as the rim, so the cone rises out of the roll instead of standing on a plate.
        let base = partyRim.grown(-1), paper = Material.rose, gold = Material.gold
        let tip = base.center + (base.left - base.right).perpendicular / max(base.half * 2, 0.001) * 58
        func edge(_ climb: Double) -> [CGPoint] {
            Ring(left: mix(base.left, tip, climb), right: mix(base.right, tip, climb)).front
        }

        // The cone stands inside the roll: it hides the far side and is hidden by the near one.
        drawPartyRim(in: context)
        let cone = Path(edge(0) + [tip.point])
        context.fill(cone, with: .color(paper.base.color))
        for (low, color) in [(0.15, Material.cream.light), (0.39, gold.light), (0.63, Material.cream.light)] {
            context.fill(Path(edge(low) + edge(low + 0.125).reversed()), with: .color(color.color))
        }
        // Light runs down a cone in straight lines from its tip.
        let right = base.right - tip, left = base.left - tip
        let start = atan2(right.y, right.x) - 0.1, sweep = (atan2(left.y, left.x) - start) / (2 * .pi)
        context.fill(cone, with: .conicGradient(Gradient(stops: [
            .init(color: paper.deep.opacity(0.75), location: sweep * 0.08),
            .init(color: paper.deep.opacity(0.34), location: sweep * 0.24),
            .init(color: paper.deep.opacity(0.1), location: sweep * 0.4),
            .init(color: paper.deep.opacity(0), location: sweep * 0.56),
            .init(color: .white.opacity(0), location: sweep * 0.56),
            .init(color: .white.opacity(0.42), location: sweep * 0.74),
            .init(color: .white.opacity(0), location: sweep * 0.9),
            .init(color: paper.deep.opacity(0), location: sweep * 0.9),
            .init(color: paper.deep.opacity(0.25), location: sweep),
        ]), center: tip.point, angle: .radians(start)))
        context.inside(cone) {
            $0.shade(under: Path(base.front, closed: false), paper.deep.opacity(0.7), drop: Vec(0, -3), width: 10)
        }
        drawPartyRim(front: true, in: context)
        context.pompom(mix(base.center, tip, 0.97).point, 10, Material(
            light: gold.light, base: gold.base.mixed(with: gold.light, 0.3), deep: gold.deep.mixed(with: gold.base, 0.4)))
    }
}
