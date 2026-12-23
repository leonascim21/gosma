import SwiftUI

/// Headphones clamped on the head: the band follows the goo, the cups press into its sides.
extension HatArt {
    private struct Cup {
        let center: Vec
        /// Which way it faces on screen.
        let angle: Double
    }

    private var cupSize: Double { mix(0.8, 1, smoothstep(0.45...0.8, frame.stretchY)) }

    private var cups: (left: Cup, right: Cup) {
        // Eye height, and a little toward us from the side of the head.
        let ring = frame.ring(at: -52)
        func cup(_ turn: Double, _ lean: Double) -> Cup {
            Cup(center: ring.point(turn), angle: ring.angle + lean)
        }
        return (cup(.pi - 0.3, 0.06), cup(0.3, -0.06))
    }

    /// Over the head from ear to ear, `gap` away from the goo and a little more at its shoulders.
    private func arch(_ gap: Double) -> [Vec] {
        let count = frame.outline.count
        return stride(from: -4, through: 4, by: 2).map { index in
            func at(_ i: Int) -> Vec { frame.outline[(i + count) % count] }
            let along = at(index + 2) - at(index - 2)
            return at(index) - along.perpendicular / max(along.length, 0.001) * (gap + Double(abs(index)) * 0.4)
        }
    }

    /// The springy band itself: it bridges dents in the goo, so every point that hangs below a line
    /// between two others is lifted to it, and it bends evenly from cup to cup.
    private func band(_ gap: Double) -> Path {
        let (left, right) = cups
        func hinge(_ cup: Cup, _ side: Double, _ y: Double) -> Vec {
            cup.center + Vec(side * (2.5 + gap), y).rotated(by: cup.angle) * cupSize
        }
        let points = [hinge(left, -1, -8)] + arch(gap) + [hinge(right, 1, -8)]
        let taut = points.indices.map { i in
            var point = points[i]
            for a in points[..<i] {
                for b in points[(i + 1)...] where b.x - a.x > 1 {
                    point.y = min(point.y, mix(a.y, b.y, (points[i].x - a.x) / (b.x - a.x)))
                }
            }
            return point
        }
        return Path(bending: [hinge(left, -1, 6)] + taut + [hinge(right, 1, 6)])
    }

    func drawBand(in context: GraphicsContext) {
        let coal = Material.coal, rose = Material.rose, shell = band(8.5)
        // The pad fills whatever room there is between the band and the goo.
        if tones != nil { context.fill(shell, with: .color(rose.base.color)) } else { context.line(band(3.5), rose.base.color, 7) }
        context.shade(under: shell, rose.deep.opacity(0.8), drop: Vec(0, 3.5), width: 9)
        context.line(shell, coal.base.color, 8)
        let lit = band(9.3)
        context.soften(6, steps: 7) { context, width, share in context.line(lit, coal.light.opacity(share * 1.4), width) }
        context.line(band(10).trimmedPath(from: 0.24, to: 0.42), .white.opacity(0.27), 1.8)
    }

    func shadeHeadphones(_ color: Color, in context: GraphicsContext) {
        context.shade(under: Path(bending: arch(0)), color.opacity(0.6), drop: Vec(0, 1), width: 9)
        let (left, right) = cups
        for (cup, side) in [(left, -1.0), (right, 1.0)] {
            context.at(cup.center.point, angle: cup.angle, scale: Vec(cupSize, cupSize)) {
                $0.shade(under: puck(9, 17, from: 0, to: side * 6), color, drop: Vec(0, 2), width: 15)
            }
        }
    }

    func drawCups(in context: GraphicsContext) {
        let (left, right) = cups
        for (cup, side) in [(left, -1.0), (right, 1.0)] {
            context.at(cup.center.point, angle: cup.angle, scale: Vec(cupSize, cupSize)) { drawCup(side, in: $0) }
        }
    }

    /// A round slab seen in three-quarter view: an ellipse pushed along x.
    private func puck(_ rx: Double, _ ry: Double, from start: Double, to end: Double) -> Path {
        let (low, high) = (min(start, end), max(start, end)), bend = 0.5523
        var puck = Path()
        puck.move(to: pt(low, -ry))
        puck.addLine(to: pt(high, -ry))
        puck.addCurve(to: pt(high + rx, 0), control1: pt(high + rx * bend, -ry), control2: pt(high + rx, -ry * bend))
        puck.addCurve(to: pt(high, ry), control1: pt(high + rx, ry * bend), control2: pt(high + rx * bend, ry))
        puck.addLine(to: pt(low, ry))
        puck.addCurve(to: pt(low - rx, 0), control1: pt(low - rx * bend, ry), control2: pt(low - rx, ry * bend))
        puck.addCurve(to: pt(low, -ry), control1: pt(low - rx, -ry * bend), control2: pt(low - rx * bend, -ry))
        return puck
    }

    private func drawCup(_ side: Double, in context: GraphicsContext) {
        let coal = Material.coal, rose = Material.rose
        let cushion = puck(9, 17, from: 0, to: side * 5)
        context.fill(cushion, from: coal.light.color, to: coal.base.color, y: -18, 16)
        let shell = puck(8, 15.5, from: side * 5, to: side * 11)
        context.inside(cushion) { context in
            if let tones { context.glow(tones.base.opacity(0.5), at: pt(side * -3, 15), 13, 9) }
            context.shade(under: shell, coal.deep.opacity(0.7), drop: Vec(0, 1), width: 6)
        }
        context.fill(shell, from: rose.base.color, to: rose.deep.color, y: -14, 13)
        let face = Path(ellipseAt: pt(side * 11, 0), 8, 15.5)
        context.fill(face, with: .radialGradient(rose.gradient, center: pt(side * 11 - 3, -7), startRadius: 0, endRadius: 24))
        context.glow(.white.opacity(0.3), at: pt(side * 11 - 2.5, -7.5), 2.8, 5, core: 0.3)
    }
}
