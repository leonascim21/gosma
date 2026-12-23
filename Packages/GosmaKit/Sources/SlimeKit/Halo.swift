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
        func stroke(_ far: Color, _ near: Color, _ width: Double, rise: Double) {
            context.stroke(hoop.offsetBy(dx: 0, dy: -rise), with: .linearGradient(
                Gradient(colors: [far, near]), startPoint: pt(0, center.y - 7), endPoint: pt(0, center.y + 6)), lineWidth: width)
        }
        context.glow(gold.light.opacity(0.6), at: center, 52, 23, core: 0.15)
        let far = gold.deep.mixed(with: gold.base, 0.55), near = gold.deep.mixed(with: gold.base, 0.8)
        stroke(far.color, near.color, 7.4, rise: 0)
        // Rounder toward the top of the tube, where the light falls.
        for step in 1...9 {
            let t = Double(step) / 9
            stroke(gold.base.opacity(0.28), gold.light.opacity(0.28), mix(7.2, 1.6, t), rise: t * 1.3)
        }
        let shine = ring.arc(from: 2.75, to: 1.6)
        context.stroke(Path(shine, closed: false).offsetBy(dx: 0, dy: -1.3), with: .linearGradient(
            Gradient(colors: [.white, .white.opacity(0)]), startPoint: shine[8], endPoint: shine[24]
        ), style: StrokeStyle(lineWidth: 1.9, lineCap: .round))
    }
}
