import SwiftUI

extension HatArt {
    func drawHalo(in context: GraphicsContext) {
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
}
