import SwiftUI

extension HatArt {
    func drawBow(in context: GraphicsContext) {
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
}
