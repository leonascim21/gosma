import SwiftUI

extension HatArt {
    func drawBrim(in context: GraphicsContext) {
        context.at(pt(0, 4)) { context in
            context.solid(Path(ellipseAt: .zero, 45, 11), .midnight)
        }
    }

    func drawWizard(in context: GraphicsContext) {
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
}
