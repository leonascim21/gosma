import DuelCore
import SwiftUI

/// Draws neckwear around the slime's "neck", the ring of goo just under the smile.
struct NeckwearArt {
    private let neckwear: SlimeNeckwear
    private let left, right, middle: Vec
    private let slump: Double
    private let sway: Double
    private let squash: Vec
    private let frame: BodyFrame
    private let chin: Double
    private let tones: SlimeTones?

    init(_ neckwear: SlimeNeckwear, frame: BodyFrame, tones: SlimeTones?, chin: Double = -40, sway: Double = 0) {
        self.frame = frame
        self.chin = chin
        self.tones = tones
        self.neckwear = neckwear
        let sides = frame.sides(at: -26)
        // On a puddle it slides aside instead of covering the mouth.
        slump = 1 - smoothstep(0.42...0.56, frame.stretchY)
        squash = Vec(1, frame.stretchY.clamped(to: 0.55...1.1))
        let neck = frame.map(Vec(38 * slump, -18))
        middle = Vec(neck.x, max(neck.y, min(chin + 9 * squash.y, 2 + 2.5 * slump)))
        // A band that lost its neck lies around the foot of the puddle.
        let foot = Vec(0, middle.y - 5)
        left = mix(sides.left, Vec(sides.left.x * 0.86, foot.y), slump)
        right = mix(sides.right, Vec(sides.right.x * 0.86, foot.y), slump)
        self.sway = sway + 0.25 * slump
    }

    /// The ring around the neck at the resting height `restY`, kept off the chin and off the floor.
    private func neck(_ restY: Double, growth: Double) -> Ring {
        var ring = frame.ring(at: restY)
        ring.tip *= frame.stretchY.clamped(to: 0.3...1)
        return ring.grown(growth)
    }

    func draw(in context: GraphicsContext, on body: Path?) {
        guard neckwear != .none else { return }
        switch neckwear {
        case .none: break
        case .bowtie: drawBowtie(in: context)
        case .scarf: drawScarf(in: context, on: body)
        case .medal:
            wrapped(in: context, by: body) { drawRibbon(in: $0) }
            drawMedal(in: context)
        case .bell:
            drawCollar(in: context)
            drawBell(in: context)
        }
    }

    private func wrapped(in context: GraphicsContext, by body: Path?, _ draw: (GraphicsContext) -> Void) {
        if let body { context.inside(body, draw) } else { draw(context) }
    }

    /// A band hugging the front of the body; `overhang` lets thick cloth bulge past its edge.
    private func band(_ thickness: Double, overhang: Double) -> Path {
        let half = thickness / 2 * squash.y
        let a = left + Vec(-overhang, 0), b = right + Vec(overhang, 0)
        // A quadratic passes through half its control point's height.
        let control = Vec(middle.x, middle.y * 2 - (a.y + b.y) / 2)
        var path = Path()
        path.move(to: pt(a.x, a.y - half))
        path.addQuadCurve(to: pt(b.x, b.y - half), control: pt(control.x, control.y - half))
        path.addQuadCurve(to: pt(b.x, b.y + half), control: pt(b.x + overhang * 2.6, b.y))
        path.addQuadCurve(to: pt(a.x, a.y + half), control: pt(control.x, control.y + half))
        path.addQuadCurve(to: pt(a.x, a.y - half), control: pt(a.x - overhang * 2.6, a.y))
        path.closeSubpath()
        return path
    }

    private func drawScarf(in context: GraphicsContext, on body: Path?) {
        let wool = Material.ruby
        var upper = neck(-37, growth: 3), lower = neck(-22, growth: 4)
        // Room for the chin; the cloth slides down rather than covering the mouth.
        let slide = max(0, chin + 2 - upper.point(.pi / 2).y).clamped(to: 0...10)
        (upper, lower) = (upper.grown(slide * 0.3, drop: slide), lower.grown(slide * 0.3, drop: slide))
        let knot = mix(upper.point(1.02), lower.point(1.02), 0.5)

        if let body, let tones {
            context.inside(body) { context in
                context.shade(under: Path(lower.front, closed: false), tones.deep.opacity(0.75))
                context.at(knot.point, angle: -0.1 - sway * 0.6, scale: squash) {
                    $0.shade(under: tail, tones.deep.opacity(0.6), width: 10)
                }
            }
        }

        for (angle, length) in [(0.30, 0.82), (-0.1, 1.0)] {
            context.at(knot.point, angle: angle - sway * 0.6, scale: squash * Vec(1, length)) { drawTail(in: $0) }
        }

        let wrap = Path(wrapping: upper, lower, bulge: 4)
        context.fillBand(wrap, upper, lower, wool)
        context.inside(wrap) { context in
            for index in 0..<7 {
                let turn = (Double(index) + 0.35) / 7 * .pi
                let stripe = [upper.point(turn), upper.point(turn + 0.17), lower.point(turn + 0.27), lower.point(turn + 0.1)]
                context.fill(Path(stripe.map(\.point)), with: .color(Material.cream.base.color))
            }
            // Two soft folds, following the body around.
            for (height, strength) in [(0.36, 0.35), (0.7, 0.45)] {
                let fold = Path(zip(upper.front, lower.front).map { a, b in pt(mix(a.x, b.x, height), mix(a.y, b.y, height)) }, closed: false)
                context.line(fold, wool.deep.opacity(strength), 1.6)
                context.line(fold.offsetBy(dx: 0, dy: 1.7), .white.opacity(0.22), 1.4)
            }
            context.roundOff(wrap, around: lower.grown(4), wool)
        }
        context.at(knot.point, angle: -0.25 - sway * 0.3, scale: squash) { context in
            let bundle = Path(roundedRect: CGRect(x: -8.5, y: -10, width: 17, height: 20), cornerRadius: 8)
            context.shade(under: bundle, wool.deep.opacity(0.6), drop: Vec(1, 1.5), width: 7)
            context.fill(bundle, with: .radialGradient(wool.gradient, center: pt(-4, -6), startRadius: 0, endRadius: 21))
            context.inside(bundle) { context in
                for x in [-2.5, 3.0] {
                    var fold = Path()
                    fold.move(to: pt(x, -11))
                    fold.addQuadCurve(to: pt(x, 11), control: pt(x + 4, 0))
                    context.line(fold, wool.deep.opacity(0.4), 1.5)
                }
            }
        }
    }

    /// One end of the scarf, hanging from the knot at the origin.
    private var tail: Path {
        var tail = Path()
        tail.move(to: pt(-5, 2))
        tail.addQuadCurve(to: pt(-8, 27), control: pt(-8, 14))
        tail.addLine(to: pt(8, 27))
        tail.addQuadCurve(to: pt(5, 2), control: pt(8, 14))
        tail.closeSubpath()
        return tail
    }

    private func drawTail(in context: GraphicsContext) {
        let wool = Material.ruby
        for index in 0..<6 {
            let x = -6.6 + 13.2 * Double(index) / 5
            context.line(Path([pt(x, 25), pt(x * 1.06, 31)], closed: false), wool.deep.mixed(with: wool.base, 0.35).color, 2.1)
        }
        context.fill(tail, Gradient(colors: [wool.deep.color, wool.base.color, wool.base.color]), from: pt(0, 3), to: pt(0, 27))
        context.inside(tail) { context in
            context.fill(Path(CGRect(x: -10, y: 16.5, width: 20, height: 5)), with: .color(Material.cream.base.color))
            context.fill(tail, Gradient(colors: [.white.opacity(0.18), .clear, wool.deep.opacity(0.5)]), from: pt(-8, 0), to: pt(8, 0))
        }
    }

    private func drawBowtie(in context: GraphicsContext) {
        context.at(pt(middle.x, middle.y + 1), angle: sway * 0.7, scale: squash) { context in
            for side in [-1.0, 1.0] {
                context.at(.zero, scale: Vec(side, 1)) { context in
                    var wing = Path()
                    wing.move(to: pt(2, -3))
                    wing.addCurve(to: pt(21, -10.5), control1: pt(8, -7), control2: pt(16, -13))
                    wing.addQuadCurve(to: pt(21, 10.5), control: pt(25, 0))
                    wing.addCurve(to: pt(2, 3), control1: pt(16, 13), control2: pt(8, 7))
                    context.solid(wing, .ocean)
                    context.inside(wing) { context in
                        for spot in [pt(11, -4.5), pt(18.5, -6), pt(14.5, 2), pt(21, 2.5), pt(17, 9)] {
                            context.fill(Path(ellipseAt: spot, 1.6, 1.6), with: .color(.white.opacity(0.95)))
                        }
                    }
                }
            }
            context.solid(Path(roundedRect: CGRect(x: -5, y: -6, width: 10, height: 12), cornerRadius: 4), .ocean)
            context.fill(Path(ellipseAt: pt(-1.4, -2.8), 1.8, 1.3), with: .color(.white.opacity(0.8)))
        }
    }

    private func drawRibbon(in context: GraphicsContext) {
        let knot = middle + Vec(0, 5)
        for (edge, inset) in [(left, 13.0), (right, -13)] {
            var strap = Path()
            strap.move(to: pt(edge.x + inset * 0.2, edge.y - 6))
            strap.addQuadCurve(to: knot.point, control: pt(mix(edge.x, knot.x, 0.5), knot.y - 3))
            context.stroke(strap, with: .color(Material.ocean.deep.color), lineWidth: 9)
            context.stroke(strap, with: .color(Material.ocean.base.color), lineWidth: 7)
            context.stroke(strap, with: .color(Material.cream.light.color), lineWidth: 2)
        }
    }

    private func drawMedal(in context: GraphicsContext) {
        context.at(pt(middle.x, middle.y + 3), angle: sway * 0.8, scale: squash) { context in
            context.at(pt(0, 9)) { context in
                context.fill(Path(ellipseAt: pt(0.6, 1.6), 12, 12), with: .color(Material.gold.deep.opacity(0.5)))
                context.ball(.zero, 11.5, .gold)
                context.stroke(Path(ellipseAt: .zero, 8.8, 8.8), with: .color(Material.gold.deep.opacity(0.7)), lineWidth: 1.2)
                context.fill(.star(at: pt(0, 0.4), 6.2), from: .white, to: Material.gold.light.color, y: -6, 6)
            }
        }
    }

    private func drawCollar(in context: GraphicsContext) {
        context.cloth(band(8, overhang: 1.5), .ruby, rim: 0.9)
    }

    private func drawBell(in context: GraphicsContext) {
        context.at(pt(middle.x, middle.y + 1), angle: sway * 1.1, scale: squash) { context in
            context.stroke(Path(ellipseAt: pt(0, 1), 3, 3), with: .color(Material.gold.deep.color), lineWidth: 2.2)
            context.at(pt(0, 11)) { context in
                context.ball(.zero, 10.5, .gold)
                var slit = Path()
                slit.move(to: pt(-10, -0.6))
                slit.addQuadCurve(to: pt(10, -0.6), control: pt(0, 4.6))
                context.line(slit, Material.gold.deep.color, 1.8)
                context.line(Path([pt(0, 4), pt(0, 8.6)], closed: false), Material.cocoa.deep.color, 2)
                context.fill(Path(ellipseAt: pt(0, 4), 2.1, 2.1), with: .color(Material.cocoa.deep.color))
            }
        }
    }
}
