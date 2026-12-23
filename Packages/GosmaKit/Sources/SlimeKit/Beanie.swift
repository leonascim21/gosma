import SwiftUI

/// A knitted beanie pulled over the head: the wool follows the goo underneath it.
extension HatArt {
    /// The folded brim, between two rings around the head.
    var beanieCuff: (upper: Ring, lower: Ring) {
        // Pulled down snugly, except over a puddle, where it would swallow the face.
        let half = mix(30, 47, smoothstep(0.45...0.8, frame.stretchY))
        let lower = frame.seat(halfWidth: half).grown(3, drop: 1)
        return (lower.grown(-1.5, drop: -11.5), lower)
    }

    func drawBeanie(in context: GraphicsContext) {
        let (upper, lower) = beanieCuff, blue = Material.ocean
        // Wool stands a little proud of the head, with room to spare at the top.
        let top = frame.headTop + Vec(0, -16), rise = top - upper.center
        context.pompom(pt(top.x, top.y - 6), 11.5, .cream)

        /// Seen as a globe: `turn` around the brim, `climb` toward the pompom.
        func wool(_ turn: Double, _ climb: Double) -> CGPoint {
            (upper.center + (upper.point(turn) - upper.center) * pow(cos(climb), 0.85) + rise * sin(climb)).point
        }
        let climbs = (0...16).map { Double($0) / 16 * .pi / 2 }
        var dome = Path(climbs.map { wool(.pi, $0) } + climbs.reversed().map { wool(0, $0) }, closed: false)
        dome.addLines(upper.front.reversed())
        dome.closeSubpath()
        let light = pt(upper.left.x + upper.half * 0.62, top.y + 6)
        context.fill(dome, with: .radialGradient(blue.gradient, center: light, startRadius: 0, endRadius: upper.half * 1.75))
        context.inside(dome) { context in
            // Ribs run from the brim to the pompom like the lines of longitude on a globe.
            for index in 1..<14 {
                let turn = Double(index) / 14 * .pi
                let rib = Path(climbs.map { wool(turn, $0) }, closed: false)
                context.line(rib, blue.deep.opacity(0.30), 1 + 1.6 * sin(turn))
                context.line(rib.offsetBy(dx: 1.6, dy: 0), blue.light.opacity(0.22), 0.6 + 1.2 * sin(turn))
            }
            // The brim is folded over the crown and shades it.
            context.shade(under: Path(upper.front, closed: false), blue.deep.opacity(0.7), drop: Vec(0, -1), width: 12)
        }

        let cuff = Path(wrapping: upper, lower, bulge: 3)
        context.fillBand(cuff, upper, lower, .cream)
        context.inside(cuff) { context in
            for index in 0...22 {
                let turn = (Double(index) + 0.5) / 23 * .pi
                let groove = Path([upper.point(turn).point, lower.point(turn).point], closed: false)
                context.line(groove, Material.cream.deep.opacity(0.62), 0.7 + 1.1 * sin(turn))
            }
            context.roundOff(cuff, around: lower.grown(3), .cream)
            // The goo throws a little of its colour back up.
            if let tones { context.shade(under: Path(lower.front, closed: false), tones.base.opacity(0.4), drop: Vec(0, 1), width: 8) }
        }
    }
}

extension Path {
    /// The visible front of a thick, soft band: cloth plumps past the edge of the body where it turns away.
    init(wrapping upper: Ring, _ lower: Ring, bulge: Double) {
        self.init()
        let end = 0.2
        let top = upper.arc(from: .pi - end, to: end), bottom = lower.arc(from: end, to: .pi - end)
        func corner(_ a: Vec, _ b: Vec, _ side: Double) -> [Vec] {
            let out = (upper.right - upper.left) / max(upper.half * 2, 0.001) * (bulge * side)
            return [mix(a, b, 0.12) + out, mix(a, b, 0.72) + out]
        }
        let right = corner(upper.right, lower.right, 1), left = corner(lower.left, upper.left, -1)
        addLines(top)
        addCurve(to: bottom[0], control1: right[0].point, control2: right[1].point)
        addLines(bottom)
        addCurve(to: top[0], control1: mix(left[0], left[1], 0.1).point, control2: left[1].point)
        closeSubpath()
    }
}
