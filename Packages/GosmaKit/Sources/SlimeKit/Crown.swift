import SwiftUI

extension HatArt {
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

    func drawCrownBack(in context: GraphicsContext) {
        context.fill(crownWall(front: false), from: Material.gold.base.color, to: Material.gold.deep.color, y: -30, 0)
    }

    func drawCrown(in context: GraphicsContext) {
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
}
