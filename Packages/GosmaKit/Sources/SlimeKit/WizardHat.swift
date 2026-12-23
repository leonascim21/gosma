import SwiftUI

/// A soft felt hat: a wide brim around the head and a tall point that flops over.
extension HatArt {
    /// 1 on a head, 0 on a puddle, where a full-size brim would swallow the face.
    private var wizardRoom: Double { smoothstep(0.45...0.8, frame.stretchY) }

    /// Where the point of the hat meets its brim, all around the head.
    private var wizardSeat: Ring { frame.seat(halfWidth: mix(27, 35, wizardRoom)).grown(1.5, drop: 1) }

    /// The outer edge of the brim: dips at the front and back, curls up at the sides.
    private func wizardEdge(from start: Double, to end: Double) -> [Vec] {
        let seat = wizardSeat, room = wizardRoom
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

    func drawWizard(in context: GraphicsContext) {
        drawBrim(in: context)
        let seat = wizardSeat, felt = Material.midnight, gold = Material.gold
        let out = (seat.right - seat.left) / max(seat.half * 2, 0.001), up = -out.perpendicular
        let sway = angle * 12 + sin(time * 1.6) * 1.2
        func spine(_ climb: Double) -> Vec {
            let rest = 1 - climb, early = 3 * rest * rest * climb, late = 3 * rest * climb * climb, end = climb * climb * climb
            return seat.center + out * (early * -7 + late * (3 + sway * 0.6) + end * (34 + sway)) + up * (early * 32 + late * 67 + end * 42)
        }
        let cone = Cone(on: seat, spine: spine) { mix(seat.half, 2.5, pow($0, 0.76)) }
        let outline = cone.outline
        context.fill(outline, with: .color(felt.base.color))
        context.inside(outline) { context in
            context.roundOff(cone, light: felt.light.color, shade: felt.deep)
            for (turn, climb, size) in [(2.05, 0.4, 5.8), (1.12, 0.32, 4.2), (1.5, 0.63, 3.8)] {
                context.at(cone.point(turn, climb).point, angle: cone.ring(climb).angle * 0.3, scale: Vec(sin(turn), 1)) {
                    $0.fill(.star(at: .zero, size, inner: 0.55, turn: 0.15), from: gold.light.color, to: gold.base.color, y: -size, size * 1.6)
                }
            }
        }
        context.ball(spine(1).point, 4.8, .gold)

        let lower = cone.ring(0).grown(0.8), upper = cone.ring(0.16).grown(0.8), band = Path(wrapping: upper, lower, bulge: 1)
        context.fillBand(band, upper, lower, .gold)
        let buckle = Path(roundedRect: CGRect(x: -8.5, y: -7.3, width: 17, height: 14), cornerRadius: 4.5)
        let clasp = mix(upper.point(.pi / 2), lower.point(.pi / 2), 0.5).point
        context.inside(band) { context in
            context.roundOff(band, around: lower, .gold)
            context.at(clasp, angle: seat.angle) { $0.shade(under: buckle, gold.deep.opacity(0.95), drop: Vec(0.5, 0.9), width: 5) }
        }
        context.at(clasp, angle: seat.angle) { context in
            context.fill(buckle, gold.gradient, from: pt(-5, -9), to: pt(9, 14))
            context.fill(Path(roundedRect: CGRect(x: -4.8, y: -3.8, width: 9.6, height: 7), cornerRadius: 2.2), with: .color(felt.deep.color))
        }
    }
}
