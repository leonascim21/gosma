import DuelCore
import SwiftUI

/// Draws neckwear around the slime's "neck", the ring of goo just under the smile.
struct NeckwearArt {
    let neckwear: SlimeNeckwear
    let frame: BodyFrame
    /// The goo it lies on, for shade and reflected colour. Nil when shown by itself.
    let tones: SlimeTones?
    /// 0 standing, 1 melted to a puddle.
    let melt: Double
    /// How far it swings; nothing swings that lies on the floor.
    let sway: Double
    /// Soft things flatten with the goo they lie on.
    let squash: Vec
    /// The lowest anything may hang.
    let floor: Double
    /// Where on its ring the front of it is: under the smile, or out of its way on a puddle.
    let front: Double
    let chin: Double

    init(_ neckwear: SlimeNeckwear, frame: BodyFrame, tones: SlimeTones?, chin: Double = -40, facing: Double = 0, sway: Double = 0) {
        self.neckwear = neckwear
        self.frame = frame
        self.tones = tones
        melt = 1 - smoothstep(0.44...0.66, frame.stretchY)
        // The tongue lolls out below the mouth.
        self.chin = chin + 6.5 * melt
        self.sway = sway * (1 - melt)
        squash = Vec(1, frame.stretchY.clamped(to: 0.7...1.08))
        floor = min(frame.bounds.max.y, frame.outline[frame.outline.count / 2].y + 1) + 2 * melt
        front = mix(.pi / 2 - 0.14 * facing, 1.0, melt)
    }

    func draw(in context: GraphicsContext, on body: Path?) {
        switch neckwear {
        case .none: break
        case .bowtie: drawBowtie(in: context, on: body)
        case .scarf: drawScarf(in: context, on: body)
        case .medal: drawMedal(in: context, on: body)
        case .bell: drawBell(in: context, on: body)
        }
    }

    /// Cloth around the neck from the resting height `restY` down, clear of the chin and off the floor.
    func band(at restY: Double, thickness: Double, growth: Double, gap: Double = 2) -> Band {
        func ring(at restY: Double) -> Ring { frame.ring(at: restY).grown(growth) }
        func dip(_ ring: Ring) -> Double { ring.point(.pi / 2).y }
        // It slides down the goo rather than covering the mouth.
        let height = min(restY + max(0, chin + gap - dip(ring(at: restY))), -18)
        // A puddle has no neck: there it lies around the foot.
        let foot = frame.foot.grown(growth), flat = thickness * 0.68
        func melted(_ ring: Ring, _ drop: Double) -> Ring {
            let foot = foot.grown(0, drop: drop)
            var ring = Ring(left: mix(ring.left, foot.left, melt), right: mix(ring.right, foot.right, melt))
            ring.tip = mix(Ring.tip * min(frame.stretchY, 1), 0.05, melt)
            return ring
        }
        var upper = melted(ring(at: height), -flat / 2), lower = melted(ring(at: height + thickness), flat / 2)
        let tall = dip(lower) - dip(upper), bottom = min(max(dip(upper), chin + gap) + tall, floor)
        let top = min(max(dip(upper), chin + gap), bottom - tall * 0.7)
        upper.tip += (top - dip(upper)) / max(upper.half, 1)
        lower.tip += (bottom - dip(lower)) / max(lower.half, 1)
        return Band(upper: upper, lower: lower)
    }

    /// Runs `draw` clipped to the goo, with the colour of a shade on it.
    func onGoo(_ context: GraphicsContext, _ body: Path?, _ draw: (GraphicsContext, SlimeTones) -> Void) {
        guard let body, let tones else { return }
        context.inside(body) { draw($0, tones) }
    }

    /// A slim, slightly padded collar. `load` is the outline of what hangs in front of it, for its shade.
    func drawCollar(_ band: Band, _ material: Material, under load: Path, in context: GraphicsContext) {
        if tones == nil { drawInside(of: band, material, in: context) }
        let strap = band.outline(bulge: 1)
        context.fill(strap, with: .color(material.base.color))
        context.inside(strap) { context in
            context.shade(under: band.line(0.3), material.light.opacity(0.75), drop: .zero, width: 5, steps: 8)
            context.shade(under: band.line(1), material.deep.opacity(0.85), drop: .zero, width: 6, steps: 8)
            context.roundOff(strap, around: band.lower.grown(2), material)
            context.shade(under: load, material.deep.opacity(0.7), drop: Vec(0.8, 0.8), width: 7, steps: 6)
            reflect(under: band.line(1), in: context)
        }
    }

    /// The far side of a loop, seen only when nobody wears it.
    func drawInside(of band: Band, _ material: Material, in context: GraphicsContext) {
        let far = Path(band.upper.back + band.lower.back.reversed())
        context.fill(far, Gradient(colors: [material.deep.color, material.deep.mixed(with: material.base, 0.55).color, material.deep.color]),
                     from: band.upper.left.point, to: band.upper.right.point)
    }

    /// The goo throws a little of its colour back up.
    func reflect(under edge: Path, in context: GraphicsContext, width: Double = 4) {
        guard let tones else { return }
        context.shade(under: edge, tones.base.opacity(0.45), drop: Vec(0, 0.5), width: width, steps: 5)
    }
}

/// A strip lying around the body between two rings.
struct Band {
    var upper, lower: Ring
    /// Something heavy at the turn `front` can pull it down there, into a V.
    var front = Double.pi / 2
    var pull = 0.0

    /// `turn` as on a `Ring`; `height` 0 is the upper edge, 1 the lower.
    func point(_ turn: Double, _ height: Double) -> Vec {
        let across = cos(turn), peak = cos(front)
        let slack = across > peak ? (across - peak) / (1 - peak) : (peak - across) / (1 + peak)
        return mix(upper.point(turn), lower.point(turn), height) + Vec(0, pull * (1 - slack)).rotated(by: upper.angle)
    }

    func line(_ height: Double, from start: Double = .pi, to end: Double = 0) -> Path {
        Path(points(height, start, end), closed: false)
    }

    /// All that shows of it, rounding the sides of the goo and standing `bulge` proud of them.
    func outline(bulge: Double = 0) -> Path {
        let end = 0.22, out = (upper.right - upper.left) / max(upper.half * 2, 0.001) * bulge
        var path = line(0, from: .pi - end, to: end)
        path.addCurve(to: point(end, 1).point, control1: (point(0, 0.15) + out).point, control2: (point(0, 0.75) + out).point)
        path.addLines(points(1, end, .pi - end))
        path.addCurve(to: point(.pi - end, 0).point, control1: (point(.pi, 0.75) - out).point, control2: (point(.pi, 0.15) - out).point)
        path.closeSubpath()
        return path
    }

    /// Part of the strip, between two turns and two heights. `slant` turns its lower edge further.
    func strip(from start: Double = .pi, to end: Double = 0, _ heights: ClosedRange<Double> = 0...1, slant: Double = 0) -> Path {
        Path(points(heights.lowerBound, start, end) + points(heights.upperBound, start + slant, end + slant).reversed())
    }

    private func points(_ height: Double, _ start: Double, _ end: Double) -> [CGPoint] {
        (0...24).map { point(mix(start, end, Double($0) / 24), height).point }
    }
}
