import SwiftUI

/// A ring of light floating above the head, level with everything else the slime wears.
extension HatArt {
    /// The light it throws on the goo, weaker the higher it hops.
    func drawHaloLight(_ tones: SlimeTones, in context: GraphicsContext) {
        let strength = 1 - smoothstep(5...60, -offset.y), light = tones.light
        // Added to the goo's own colour, as light is; mixing yellow into purple would only make grey.
        let warm = Tone(min(light.red + 0.36, 1), min(light.green + 0.19, 1), light.blue * 0.93)
        context.at(frame.headTop.point, angle: frame.headAngle) { context in
            context.glow(warm.opacity(0.85 * strength), at: pt(0, 1), 52, 22)
            context.glow(warm.mixed(with: .white, 0.6).opacity(0.7 * strength), at: pt(0, -1), 30, 8)
        }
    }

    func drawHalo(in context: GraphicsContext) {
        let gold = Material.gold, ring = Ring(center: Vec(0, -25 + 2 * sin(time * 2.2)), half: 31)
        let center = ring.center.point, hoop = Path(ring.arc(from: 0, to: 2 * .pi, steps: 64))
        /// Colours run from the far side of the ring to the near one.
        func stroke(_ far: Color, _ near: Color, _ width: Double, rise: Double = 0) {
            context.stroke(hoop.offsetBy(dx: 0, dy: -rise), with: .linearGradient(
                Gradient(colors: [far, near]), startPoint: pt(0, center.y - 7), endPoint: pt(0, center.y + 6)), lineWidth: width)
        }
        context.glow(gold.light.opacity(0.6), at: center, 52, 23, core: 0.15)
        stroke(gold.deep.mixed(with: gold.base, 0.3).color, gold.deep.mixed(with: gold.base, 0.72).color, 7)
        for (width, share) in [(6.0, 0.3), (5.0, 0.35), (4.0, 0.4), (3.0, 0.45), (2.0, 0.5)] {
            stroke(gold.base.opacity(share), gold.light.opacity(share), width, rise: (7 - width) * 0.18)
        }
        context.line(Path(ring.arc(from: 2.75, to: 1.9), closed: false).offsetBy(dx: 0, dy: -1), .white.opacity(0.95), 2)
    }
}
