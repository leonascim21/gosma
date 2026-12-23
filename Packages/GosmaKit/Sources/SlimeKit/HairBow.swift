import SwiftUI

/// A satin bow pinned to the side of the head, turned and bent with the goo it sits on.
extension HatArt {
    /// The spot under the knot, how the head slopes there, and the bow's size.
    private var pin: (spot: Vec, angle: Double, size: Double) {
        let slope = frame.outline[4] - frame.outline[1], along = slope / max(slope.length, 0.001)
        // Smaller and higher on a puddle, whose eyes are right below it.
        let room = smoothstep(0.45...0.8, frame.stretchY)
        let spot = mix(frame.outline[2], frame.outline[3], 0.35) + along.perpendicular * mix(1, 5, room)
        return (spot, atan2(slope.y, slope.x) * 0.8, mix(0.7, 1, room))
    }

    var bowBrim: Double { pin.spot.y + 19 * pin.size }

    /// Bow space: the knot at the origin, x along the slope of the head.
    private func pinned(_ context: GraphicsContext, _ draw: (GraphicsContext) -> Void) {
        let (spot, slope, size) = pin
        context.at(spot.point, angle: slope, scale: Vec(size, size), draw)
    }

    func shadeBow(_ color: Color, in context: GraphicsContext) {
        pinned(context) { context in
            for side in [-1.0, 1.0] {
                context.shade(under: loop(side), color.opacity(0.8), width: 12)
                context.shade(under: tail(side), color.opacity(0.7), drop: Vec(1, 2), width: 7)
            }
        }
    }

    func drawBow(in context: GraphicsContext) {
        let satin = Material.ruby
        pinned(context) { context in
            for side in [-1.0, 1.0] { drawTail(side, satin, in: context) }
            for side in [-1.0, 1.0] { drawLoop(side, satin, in: context) }
            drawKnot(satin, in: context)
        }
    }

    /// Loops flap a little as the slime moves.
    private func flap(_ side: Double) -> Double { side * 0.05 + ((angle - frame.headAngle) * 0.5).clamped(to: -0.25...0.25) }

    private func loop(_ side: Double, lift: Double = 0) -> Path {
        var loop = Path()
        loop.move(to: pt(1, -4))
        loop.addCurve(to: pt(22, -15.5), control1: pt(7, -9), control2: pt(14, -16))
        loop.addCurve(to: pt(28.5, 1), control1: pt(28.5, -15), control2: pt(30.5, -7))
        loop.addCurve(to: pt(20, 10.5), control1: pt(27, 8), control2: pt(25, 11))
        loop.addCurve(to: pt(1, 4), control1: pt(13, 10), control2: pt(7, 7))
        loop.closeSubpath()
        return loop.applying(CGAffineTransform(rotationAngle: flap(side) - side * lift).scaledBy(x: side, y: 1))
    }

    private func tail(_ side: Double) -> Path {
        // The one on the side of the eye is shorter.
        let reach = side > 0 ? 0.8 : 1.05
        var tail = Path()
        tail.move(to: pt(-2, 2))
        tail.addCurve(to: pt(10, 20), control1: pt(1, 9), control2: pt(4, 16))
        tail.addLine(to: pt(14.5, 17.5))
        tail.addLine(to: pt(20, 18.5))
        tail.addCurve(to: pt(5, 1), control1: pt(14, 13), control2: pt(9, 7))
        tail.closeSubpath()
        return tail.applying(CGAffineTransform(rotationAngle: flap(side) * 0.6 + (side > 0 ? 0.12 : -0.2)).scaledBy(x: side, y: 1).scaledBy(x: reach, y: reach))
    }

    private func drawTail(_ side: Double, _ satin: Material, in context: GraphicsContext) {
        let tail = tail(side)
        context.fill(tail, Gradient(colors: [satin.deep.color, satin.base.mixed(with: satin.deep, 0.25).color, satin.base.color]),
                     from: pt(side * 3, 4), to: pt(side * 15, 19))
        if let tones {
            context.inside(tail) { $0.glow(tones.base.opacity(0.45), at: pt(side * 13, 21), 12, 6) }
        }
    }

    private func drawLoop(_ side: Double, _ satin: Material, in context: GraphicsContext) {
        // The ribbon's far half, seen inside the loop above the near one.
        let far = loop(side, lift: 0.2)
        context.fill(far, Gradient(colors: [satin.deep.color, satin.deep.mixed(with: satin.base, 0.6).color]), from: pt(side * 4, 0), to: pt(side * 24, -18))
        let near = loop(side), box = near.boundingRect
        context.inside(far) { $0.shade(under: near, satin.deep.opacity(0.5), drop: Vec(0, -1), width: 6) }
        context.fill(near, with: .radialGradient(
            satin.gradient, center: pt(box.midX - 4, box.minY + box.height * 0.3), startRadius: 0, endRadius: 27))
        context.inside(near) { context in
            context.glow(satin.deep.color, at: pt(side * 3, 0), 15, 13, core: 0.2)
            // Pleats gathered by the knot.
            for (rise, reach) in [(-5.5, 19.0), (3.5, 17)] {
                var pleat = Path()
                pleat.move(to: pt(side * 2, -2))
                pleat.addQuadCurve(to: pt(side * reach, rise), control: pt(side * reach * 0.5, rise * 0.5 - 1.5))
                pleat.addQuadCurve(to: pt(side * 2, 2), control: pt(side * reach * 0.5, rise * 0.5 + 2))
                context.fill(pleat, Gradient(colors: [satin.deep.opacity(0.8), satin.deep.opacity(0)]), from: pt(side * 5, 0), to: pt(side * reach, rise))
            }
            context.at(pt(side * 18, -9.5), angle: side * -0.2) { $0.glow(.white.opacity(0.7), at: .zero, 7.5, 2.6, core: 0.25) }
        }
    }

    private func drawKnot(_ satin: Material, in context: GraphicsContext) {
        var knot = Path()
        knot.move(to: pt(-5, -7))
        knot.addQuadCurve(to: pt(5, -7), control: pt(0, -9))
        knot.addCurve(to: pt(5, 7), control1: pt(8.5, -4), control2: pt(8.5, 4))
        knot.addQuadCurve(to: pt(-5, 7), control: pt(0, 9))
        knot.addCurve(to: pt(-5, -7), control1: pt(-8.5, 4), control2: pt(-8.5, -4))
        context.fill(knot, with: .radialGradient(satin.gradient, center: pt(-2.5, -4), startRadius: 0, endRadius: 15))
        context.inside(knot) { context in
            if let tones { context.glow(tones.base.opacity(0.4), at: pt(0, 9), 8, 4) }
            context.glow(.white.opacity(0.7), at: pt(-2, -4.2), 3.4, 2.2, core: 0.3)
        }
    }
}
