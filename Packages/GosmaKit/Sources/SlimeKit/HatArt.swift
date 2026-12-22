import DuelCore
import SwiftUI

/// Draws a hat resting on, and slightly sunk into, the top of the head.
/// Hat space: origin where the head tops out, y down.
struct HatArt {
    private let hat: SlimeHat
    private let frame: BodyFrame
    private let origin: CGPoint
    private let angle: Double
    private let isAirborne: Bool
    private let time: Double

    init(_ hat: SlimeHat, frame: BodyFrame, physics: HatPhysics, time: Double) {
        self.hat = hat
        self.frame = frame
        self.time = time
        origin = (frame.headTop + physics.offset).point
        angle = physics.angle
        isAirborne = physics.offset.y < -6
    }

    func drawBehind(in context: GraphicsContext) {
        context.at(origin, angle: angle) { context in
            switch hat {
            case .crown: drawCrownBack(in: context)
            case .wizard: drawBrim(in: context)
            case .headphones: drawBand(in: context)
            default: break
            }
        }
    }

    /// The shade a hat casts on the goo below it.
    func drawContact(in context: GraphicsContext, on body: Path, tones: SlimeTones) {
        let reach: Double? = switch hat {
        case .none, .halo, .headphones: nil
        case .sprout: 9
        case .crown, .partyHat, .bow: 30
        case .beanie, .wizard: 50
        }
        guard let reach, !isAirborne else { return }
        context.inside(body) { context in
            context.at(origin, angle: angle) {
                $0.glow(tones.deep.opacity(0.55), at: pt(hat == .bow ? 16 : 1, hat == .beanie ? 22 : 8), reach, reach * 0.36, core: 0.3)
            }
        }
    }

    func drawFront(in context: GraphicsContext) {
        context.at(origin, angle: angle) { context in
            switch hat {
            case .none: break
            case .sprout: drawSprout(in: context)
            case .crown: drawCrown(in: context)
            case .partyHat: drawPartyHat(in: context)
            case .beanie: drawBeanie(in: context)
            case .wizard: drawWizard(in: context)
            case .bow: drawBow(in: context)
            case .halo: drawHalo(in: context)
            case .headphones: drawCups(in: context)
            }
        }
    }

    /// Goo climbs over whatever is pressed into it: repaints the body below the hat's hem.
    func drawMeniscus(in context: GraphicsContext, repaint: (GraphicsContext) -> Void) {
        let hem: (half: Double, y: Double, sag: Double)? = switch hat {
        case .crown: (24, 3.5, 6)
        case .partyHat: (21, 3, 6)
        case .sprout: (7, 0.5, 3)
        default: nil
        }
        guard let hem, !isAirborne else { return }
        context.at(frame.headTop.point, angle: frame.headAngle * 0.8) { context in
            var region = Path()
            region.move(to: pt(-hem.half, hem.y))
            region.addQuadCurve(to: pt(hem.half, hem.y), control: pt(0, hem.y + hem.sag * 2))
            let edge = region
            region.addQuadCurve(to: pt(-hem.half, hem.y), control: pt(0, hem.y + hem.sag * 5))
            context.inside(region) { context in
                context.at(.zero, angle: -frame.headAngle * 0.8) { context in
                    context.at(pt(-frame.headTop.x, -frame.headTop.y), repaint)
                }
            }
            context.line(edge.trimmedPath(from: 0.1, to: 0.55), .white.opacity(0.8), 1.5)
        }
    }

    // MARK: Sprout

    private func drawSprout(in context: GraphicsContext) {
        let sway = angle * 1.2 + 0.07 * sin(time * 1.9)
        var stem = Path()
        stem.move(to: pt(-0.5, 5))
        stem.addQuadCurve(to: pt(sway * 14, -19), control: pt(-2.5, -8))
        context.line(stem, Material.leaf.deep.color, 6)
        context.line(stem, Material.leaf.base.color, 3.6)
        context.at(pt(sway * 14, -18), angle: sway) { context in
            drawLeaf(length: 27, angle: -0.42, in: context)
            context.at(.zero, scale: Vec(-1, 1)) { drawLeaf(length: 21, angle: -0.68, in: $0) }
        }
    }

    private func drawLeaf(length: Double, angle: Double, in context: GraphicsContext) {
        context.at(.zero, angle: angle) { context in
            var leaf = Path()
            leaf.move(to: .zero)
            leaf.addCurve(to: pt(length, 1), control1: pt(length * 0.2, -length * 0.55), control2: pt(length * 0.8, -length * 0.5))
            leaf.addCurve(to: .zero, control1: pt(length * 0.75, length * 0.38), control2: pt(length * 0.25, length * 0.3))
            context.solid(leaf, .leaf)
            var vein = Path()
            vein.move(to: pt(2, 0))
            vein.addQuadCurve(to: pt(length * 0.82, 0), control: pt(length * 0.45, -length * 0.08))
            context.line(vein, Material.leaf.light.color, 1.5)
            context.fill(Path(ellipseAt: pt(length * 0.42, -length * 0.21), length * 0.15, length * 0.05), with: .color(.white.opacity(0.65)))
        }
    }

    // MARK: Crown

    private func crownWall(front: Bool) -> Path {
        let base = 23.0, rim = 28.0, bend = front ? 1.0 : -1.0
        func low(_ x: Double) -> Double { 3 + bend * 6 * (1 - (x / base) * (x / base)) }
        func high(_ x: Double) -> Double { -19 + bend * 6 * (1 - (x / rim) * (x / rim)) }
        let spikes = front ? 4 : 3
        var points = stride(from: -base, through: base, by: base / 8).map { pt($0, low($0)) }
        for index in stride(from: spikes * 2, through: 0, by: -1) {
            let x = -rim + rim * 2 * Double(index) / Double(spikes * 2)
            points.append(index.isMultiple(of: 2) ? pt(x, high(x) - 5) : pt(x * 0.95, high(x) + 8))
        }
        return Path(points)
    }

    private func drawCrownBack(in context: GraphicsContext) {
        context.fill(crownWall(front: false), from: Material.gold.base.color, to: Material.gold.deep.color, y: -30, 0)
    }

    private func drawCrown(in context: GraphicsContext) {
        let wall = crownWall(front: true)
        context.solid(wall, .gold, rim: 1.2)
        context.inside(wall) { context in
            var band = Path()
            band.move(to: pt(-25, -2.5))
            band.addQuadCurve(to: pt(25, -2.5), control: pt(0, 9.5))
            context.line(band, Material.gold.deep.opacity(0.45), 1.6)
            context.at(pt(-14, -8), angle: 0.12) { $0.fill(Path(ellipseAt: .zero, 2.4, 9), with: .color(.white.opacity(0.6))) }
        }
        for index in 0...4 {
            let x = -28 + 14 * Double(index)
            context.ball(pt(x, -25 + 6 * (1 - (x / 28) * (x / 28))), 3.4, .gold)
        }
        context.ball(pt(0, -1), 4.2, .ruby)
        context.ball(pt(-13.5, -2.6), 2.9, .ocean)
        context.ball(pt(13.5, -2.6), 2.9, .ocean)
    }

    // MARK: Party hat

    private func drawPartyHat(in context: GraphicsContext) {
        context.at(pt(1, 0), angle: 0.1) { context in
            var cone = Path()
            cone.move(to: pt(-20, 2))
            cone.addQuadCurve(to: pt(20, 2), control: pt(0, 14))
            cone.addQuadCurve(to: pt(1.5, -47), control: pt(9, -26))
            cone.addQuadCurve(to: pt(-1.5, -47), control: pt(0, -49))
            cone.addQuadCurve(to: pt(-20, 2), control: pt(-9, -26))
            context.solid(cone, .rose, rim: 1)
            context.inside(cone) { context in
                for (index, y) in [-34.0, -19, -3].enumerated() {
                    var stripe = Path()
                    stripe.move(to: pt(-24, y + 3))
                    stripe.addQuadCurve(to: pt(24, y - 7), control: pt(2, y + 11))
                    context.line(stripe, (index == 1 ? Material.gold.light : Material.cream.light).color, 6)
                }
                context.fill(Path([pt(22, 14), pt(22, -20), pt(3, -47), pt(8, 14)]), with: .color(Material.rose.deep.opacity(0.22)))
                context.at(pt(-6, -20), angle: 0.27) { $0.fill(Path(ellipseAt: .zero, 1.7, 15), with: .color(.white.opacity(0.55))) }
            }
            context.pompom(pt(0, -49), 8, .gold)
        }
    }

    // MARK: Beanie

    private func drawBeanie(in context: GraphicsContext) {
        var context = context
        // Pulled down snugly, except over a puddle, where it would swallow the face.
        context.translateBy(x: 0, y: mix(-9, 5, smoothstep(0.5...0.8, frame.stretchY)))
        context.scaleBy(x: 0.95, y: 0.95)
        context.pompom(pt(0, -29), 11, .cream)
        var dome = Path()
        dome.move(to: pt(-43, 14))
        dome.addCurve(to: pt(0, -23), control1: pt(-41, -9), control2: pt(-22, -23))
        dome.addCurve(to: pt(43, 14), control1: pt(22, -23), control2: pt(41, -9))
        dome.addQuadCurve(to: pt(-43, 14), control: pt(0, 26))
        dome.closeSubpath()
        context.solid(dome, .ocean)
        context.inside(dome) { context in
            for x in stride(from: -32.0, through: 32, by: 8) {
                var rib = Path()
                rib.move(to: pt(x * 1.25, 22))
                rib.addQuadCurve(to: pt(x * 0.16, -25), control: pt(x * 1.15, -10))
                context.line(rib, Material.ocean.deep.opacity(0.28), 1.7)
            }
            context.glow(.white.opacity(0.4), at: pt(-17, -8), 15, 9)
        }
        var cuff = Path()
        cuff.move(to: pt(-46, 6))
        cuff.addQuadCurve(to: pt(46, 6), control: pt(0, 17))
        cuff.addQuadCurve(to: pt(45, 18), control: pt(50, 12))
        cuff.addQuadCurve(to: pt(-45, 18), control: pt(0, 31))
        cuff.addQuadCurve(to: pt(-46, 6), control: pt(-50, 12))
        context.cloth(cuff, .cream)
        context.inside(cuff) { context in
            for x in stride(from: -42.0, through: 42, by: 6) {
                let y = 11.5 * (1 - (x / 46) * (x / 46)) / 2
                context.line(Path([pt(x, 8 + y), pt(x * 0.985, 17 + y)], closed: false), Material.cream.deep.opacity(0.75), 1.5)
            }
        }
    }

    // MARK: Wizard

    private func drawBrim(in context: GraphicsContext) {
        context.at(pt(0, 4)) { context in
            context.solid(Path(ellipseAt: .zero, 45, 11), .midnight)
        }
    }

    private func drawWizard(in context: GraphicsContext) {
        var brim = Path()
        brim.move(to: pt(-45, 3))
        brim.addCurve(to: pt(45, 3), control1: pt(-40, 22), control2: pt(40, 22))
        brim.addCurve(to: pt(-45, 3), control1: pt(28, 5), control2: pt(-28, 5))
        let sway = angle * 10 + sin(time * 1.6) * 1.2
        var cone = Path()
        cone.move(to: pt(-25, 5))
        cone.addCurve(to: pt(-2 + sway * 0.4, -44), control1: pt(-19, -12), control2: pt(-15, -34))
        cone.addCurve(to: pt(27 + sway, -47), control1: pt(6 + sway, -54), control2: pt(18 + sway, -56))
        cone.addCurve(to: pt(14 + sway * 0.4, -35), control1: pt(24 + sway, -41), control2: pt(16 + sway, -42))
        cone.addCurve(to: pt(25, 5), control1: pt(15, -22), control2: pt(20, -12))
        cone.addQuadCurve(to: pt(-25, 5), control: pt(0, 17))
        context.solid(brim, .midnight)
        context.solid(cone, .midnight)
        context.inside(cone) { context in
            var band = Path()
            band.move(to: pt(-28, -1))
            band.addQuadCurve(to: pt(28, -1), control: pt(0, 11))
            context.stroke(band, with: .linearGradient(Material.gold.gradient, startPoint: pt(-24, 0), endPoint: pt(26, 6)), lineWidth: 7)
            context.fill(.star(at: pt(-8, -18), 5, turn: 0.2), with: .color(Material.gold.light.color))
            context.fill(.star(at: pt(7, -30), 3.4, turn: -0.3), with: .color(Material.gold.light.color))
            context.fill(.star(at: pt(11, -11), 2.7), with: .color(Material.gold.light.color))
            context.at(pt(-11, -22), angle: 0.3) { $0.glow(.white.opacity(0.3), at: .zero, 5, 20) }
        }
        context.ball(pt(27 + sway, -46), 4, .gold)
        let buckle = Path(roundedRect: CGRect(x: -6, y: 0.5, width: 12, height: 9.5), cornerRadius: 2.6)
        context.solid(buckle, .gold, rim: 0.8)
        context.fill(Path(roundedRect: CGRect(x: -3, y: 3.2, width: 6, height: 4.2), cornerRadius: 1.2), with: .color(Material.midnight.deep.color))
        var edge = Path()
        edge.move(to: pt(-40, 8))
        edge.addQuadCurve(to: pt(-14, 14.6), control: pt(-30, 13.6))
        context.line(edge, .white.opacity(0.35), 1.6)
    }

    // MARK: Bow

    private func drawBow(in context: GraphicsContext) {
        context.at(pt(17, 0), angle: 0.26, scale: Vec(1.12, 1.12)) { context in
            for side in [-1.0, 1.0] {
                context.at(.zero, scale: Vec(side, 1)) { context in
                    var tail = Path()
                    tail.move(to: pt(1, 0))
                    tail.addQuadCurve(to: pt(17, 17), control: pt(8, 5))
                    tail.addLine(to: pt(12, 15.5))
                    tail.addLine(to: pt(9, 20))
                    tail.addQuadCurve(to: pt(-1, 3), control: pt(3, 12))
                    let droop = CGAffineTransform(scaleX: 1, y: smoothstep(0.35...0.9, frame.stretchY).clamped(to: 0.25...1))
                    context.solid(tail.applying(droop), Material(light: Material.ruby.base, base: Material.ruby.deep, deep: Material.ruby.deep))
                    var loop = Path()
                    loop.move(to: pt(2, -1))
                    loop.addCurve(to: pt(25, -13), control1: pt(8, -11), control2: pt(18, -19))
                    loop.addCurve(to: pt(24, 8), control1: pt(31, -7), control2: pt(31, 7))
                    loop.addCurve(to: pt(2, 2), control1: pt(17, 9), control2: pt(8, 6))
                    context.solid(loop, .ruby)
                    context.inside(loop) { context in
                        for spot in [pt(12, -7), pt(21, -10), pt(18, -1), pt(26, 1), pt(11, 3)] {
                            context.fill(Path(ellipseAt: spot, 1.9, 1.9), with: .color(.white.opacity(0.92)))
                        }
                        context.fill(Path([pt(1, -4), pt(12, 0), pt(1, 5)]), with: .color(Material.ruby.deep.opacity(0.6)))
                    }
                }
            }
            context.solid(Path(roundedRect: CGRect(x: -5.5, y: -6.5, width: 11, height: 13), cornerRadius: 5), .ruby)
            context.fill(Path(ellipseAt: pt(-1.6, -3), 2, 1.5), with: .color(.white.opacity(0.75)))
        }
    }

    // MARK: Halo

    private func drawHalo(in context: GraphicsContext) {
        context.at(pt(0, -25 + 2.2 * sin(time * 2.2)), angle: -0.07) { context in
            context.glow(Material.gold.light.opacity(0.75), at: .zero, 42, 20)
            let ring = Path(ellipseAt: .zero, 24, 7.5)
            context.stroke(ring, with: .color(Material.gold.deep.color), lineWidth: 7)
            context.stroke(ring, with: .linearGradient(Material.gold.gradient, startPoint: pt(-10, -10), endPoint: pt(14, 14)), lineWidth: 5.4)
            var shine = Path()
            shine.addArc(center: .zero, radius: 24, startAngle: .degrees(105), endAngle: .degrees(168), clockwise: false)
            context.line(shine.applying(CGAffineTransform(scaleX: 1, y: 7.5 / 24)), .white.opacity(0.95), 1.9)
        }
    }

    // MARK: Headphones

    /// Cup centres in hat space, following the sides of the body.
    private var ears: (left: Vec, right: Vec) {
        let sides = frame.sides(at: -60)
        let half = (sides.right.x - sides.left.x) / 2
        let drop = ((sides.left.y + sides.right.y) / 2 - frame.headTop.y).clamped(to: 12...46)
        return (Vec(-half - 1, drop), Vec(half + 1, drop))
    }

    private func drawBand(in context: GraphicsContext) {
        let (left, right) = ears
        var band = Path()
        band.move(to: left.point)
        band.addCurve(to: pt(0, -8), control1: pt(left.x - 2, left.y - 34), control2: pt(left.x * 0.6, -8))
        band.addCurve(to: right.point, control1: pt(right.x * 0.6, -8), control2: pt(right.x + 2, right.y - 34))
        context.line(band, Material.coal.deep.color, 9)
        context.line(band, Material.coal.base.color, 6.5)
        context.at(pt(-1, -2.4)) { $0.line(band.trimmedPath(from: 0.24, to: 0.47), .white.opacity(0.55), 1.8) }
    }

    private func drawCups(in context: GraphicsContext) {
        let (left, right) = ears
        for (ear, side) in [(left, -1.0), (right, 1.0)] {
            context.at(ear.point, angle: side * 0.08, scale: Vec(side, 1)) { context in
                context.solid(Path(roundedRect: CGRect(x: -10, y: -15, width: 13, height: 30), cornerRadius: 6.5), .coal)
                context.solid(Path(roundedRect: CGRect(x: -4, y: -17, width: 14, height: 34), cornerRadius: 7), .rose)
                context.fill(Path(ellipseAt: pt(1.2, -7), 1.9, 5.5), with: .color(.white.opacity(0.7)))
            }
        }
    }
}
