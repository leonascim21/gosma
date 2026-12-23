import SwiftUI

/// A soft felt hat: a wide brim around the head and a tall point that flops over.
extension HatArt {
    /// Where the point of the hat meets its brim, all around the head.
    private var wizardSeat: Ring { frame.seat(halfWidth: mix(27, 35, room)).grown(1.5, drop: 1) }

    /// The outer edge of the brim: dips at the front and back, curls up at the sides.
    private func wizardEdge(from start: Double, to end: Double) -> [Vec] {
        let seat = wizardSeat
        return (0...36).map { step in
            let turn = mix(start, end, Double(step) / 36)
            return seat.grown(mix(19, 25, room), drop: 1.5 * room - 3 * cos(2 * turn)).point(turn)
        }
    }

    var wizardFront: [CGPoint] { wizardEdge(from: .pi, to: 0).map(\.point) }

    /// All of it lies above the goo it covers: the head is up inside the point.
    private func drawBrim(in context: GraphicsContext) {
        let seat = wizardSeat, felt = Material.midnight
        let front = wizardEdge(from: .pi, to: 0), brim = Path((front + wizardEdge(from: 0, to: -.pi).dropFirst()).map(\.point))
        // The thickness of the felt, seen where the brim faces us.
        let lip = front.enumerated().map { index, spot in spot + Vec(0, 2.8 * sin(Double(index) / 36 * .pi)) }
        let under = Path((front + lip.reversed()).map(\.point))
        context.fill(under, with: .color(felt.deep.color))
        if let tones { context.fill(under, with: .color(tones.deep.opacity(0.15))) }
        context.fill(brim, Gradient(colors: [felt.light.color, felt.base.color, felt.deep.mixed(with: felt.base, 0.45).color]),
                     from: seat.grown(30, drop: -14).left.point, to: seat.grown(24, drop: 10).right.point)
        context.inside(brim) { context in
            context.shade(under: Path(front.map(\.point), closed: false), felt.light.opacity(0.75), drop: Vec(-1, -1), width: 7)
            context.shade(under: Path(seat.front, closed: false), felt.deep.opacity(0.7), drop: Vec(4, 1.5), width: 17)
        }
    }

    /// Rings strung from the brim to the tip. All that is drawn on the point follows them.
    private var wizardRings: [Ring] {
        let seat = wizardSeat, sway = angle * 12 + sin(time * 1.6) * 1.2
        let level = (seat.right - seat.left) / max(seat.half * 2, 0.001), up = -level.perpendicular
        func spine(_ climb: Double) -> Vec {
            let rest = 1 - climb, early = 3 * rest * rest * climb, late = 3 * rest * climb * climb, end = climb * climb * climb
            return seat.center + level * (early * -8 + late * (14 + sway * 0.6) + end * (41 + sway)) + up * (early * 32 + late * 74 + end * 45)
        }
        return (0...40).map { step in
            let climb = Double(step) / 40, along = spine(climb + 0.01) - spine(climb - 0.01)
            // Level where it leaves the brim, square to the spine from there on.
            let across = mix(level, along.perpendicular / max(along.length, 0.001), smoothstep(0...0.5, climb))
            let half = mix(2.5, seat.half, pow(1 - climb, 1.5))
            return Ring(left: spine(climb) - across * half, right: spine(climb) + across * half)
        }
    }

    func drawWizard(in context: GraphicsContext) {
        drawBrim(in: context)
        let rings = wizardRings, felt = Material.midnight, gold = Material.gold
        func seam(_ turn: Double) -> [CGPoint] { rings.map { $0.point(turn).point } }
        let point = Path(rings[0].front + seam(0) + seam(.pi).reversed())
        context.fill(point, with: .color(felt.base.color))
        context.inside(point) { context in
            context.shade(under: Path(seam(0), closed: false), felt.deep.opacity(0.9), drop: .zero, width: 44)
            context.shade(under: Path(seam(.pi), closed: false), felt.deep.opacity(0.4), drop: .zero, width: 12)
            context.shade(under: Path(seam(2.3), closed: false), felt.light.opacity(0.6), drop: .zero, width: 20)
            for (turn, step, size) in [(2.05, 16, 5.6), (1.15, 13, 4.2), (1.45, 24, 3.8)] {
                context.at(rings[step].point(turn).point, angle: rings[step].angle * 0.5, scale: Vec(sin(turn), 1)) { context in
                    let star = Path.star(at: .zero, size, inner: 0.55)
                    context.fill(star, with: .color(gold.light.color))
                    context.line(star, gold.light.color, 1.6)
                }
            }
        }
        context.ball(rings[40].center.point, 5, .gold)

        let lower = rings[0].grown(0.5), upper = rings[7].grown(0.5), band = Path(wrapping: upper, lower, bulge: 1.5)
        context.fillBand(band, upper, lower, .gold)
        let buckle = Path(roundedRect: CGRect(x: -9, y: -7.5, width: 18, height: 15), cornerRadius: 5)
        let clasp = mix(upper.point(.pi / 2), lower.point(.pi / 2), 0.5).point
        context.inside(band) { context in
            context.roundOff(band, around: lower, .gold)
            context.at(clasp, angle: lower.angle) { $0.shade(under: buckle, gold.deep.opacity(0.9), drop: Vec(0.8, 1), width: 4) }
        }
        context.at(clasp, angle: lower.angle) { context in
            context.fill(buckle, Gradient(colors: [Material.cream.light.color, gold.light.color, gold.base.color]), from: pt(-6, -9), to: pt(7, 10))
            context.fill(Path(roundedRect: CGRect(x: -5.2, y: -3.9, width: 10.4, height: 7.8), cornerRadius: 2.6), with: .color(felt.deep.color))
        }
    }
}
