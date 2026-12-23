import SwiftUI

/// A paper cone put on at a jaunty angle, its rolled rim resting on the head all the way round.
extension HatArt {
    private static let rimWidth = 7.0

    /// The middle of the rim. Lower on one side than on the other, yet touching the goo on both.
    private var partyRim: Ring {
        Ring(left: frame.seat(halfWidth: 25).left, right: frame.seat(halfWidth: 36).right)
    }

    var partyEdge: Ring { partyRim.grown(0, drop: Self.rimWidth / 2) }

    func drawPartyRim(front: Bool, in context: GraphicsContext) {
        let rim = partyRim, gold = Material.gold, width = Self.rimWidth
        let round = StrokeStyle(lineWidth: width, lineCap: .round, lineJoin: .round)
        // Both halves are cut from the same roll, so they join without a seam.
        let roll = Path(rim.arc(from: 0, to: 2 * .pi, steps: 48))
        context.inside((front ? Path(rim.front, closed: false) : roll).strokedPath(round)) { context in
            context.stroke(roll, with: .linearGradient(
                Gradient(colors: [gold.base.color, gold.base.color, gold.deep.mixed(with: gold.base, 0.3).color]),
                startPoint: rim.left.point, endPoint: rim.right.point), lineWidth: width + 2)
            context.shade(under: roll, gold.light.opacity(0.9), drop: Vec(-0.4, -1.3), width: 4.5)
            guard front else { return }
            let under = Path(rim.arc(from: .pi - 0.3, to: 0.3), closed: false)
            context.shade(under: under, gold.deep.opacity(0.55), drop: Vec(0.3, width / 2 + 0.7), width: 4.5)
            if let tones { context.shade(under: under, tones.base.opacity(0.4), drop: Vec(0, width / 2 + 1.2), width: 4) }
        }
    }

    func drawPartyHat(in context: GraphicsContext) {
        let base = partyRim.grown(-2.4), paper = Material.rose, gold = Material.gold
        let up = (base.left - base.right).perpendicular / max(base.half * 2, 0.001)
        let cone = Cone(on: base, spine: { base.center + up * (56 * $0) }, half: { mix(base.half, 2, $0) })

        let outline = cone.outline
        context.fill(outline, with: .color(paper.base.color))
        context.inside(outline) { context in
            for (low, color) in [(0.17, Material.cream.light), (0.43, Material.gold.light), (0.68, Material.cream.light)] {
                context.fill(cone.stripe(from: low, to: low + 0.13), with: .color(color.color))
            }
            context.roundOff(cone, light: .white.opacity(0.6), shade: paper.deep)
            context.shade(under: Path(base.front, closed: false), paper.deep.opacity(0.7), drop: Vec(0, -3), width: 10)
        }
        drawPartyRim(front: true, in: context)
        context.pompom((base.center + up * 60).point, 10.5, Material(
            light: gold.light, base: gold.base.mixed(with: gold.light, 0.3), deep: gold.deep.mixed(with: gold.base, 0.4)))
    }
}
