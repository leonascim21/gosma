import SwiftUI

extension HatArt {
    func drawPartyHat(in context: GraphicsContext) {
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
}
