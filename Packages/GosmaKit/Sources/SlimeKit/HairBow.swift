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

    var bowBrim: Double { pin.spot.y + 21 * pin.size }

    /// Bow space: the knot at the origin, x along the slope of the head.
    private func pinned(_ context: GraphicsContext, _ draw: (GraphicsContext) -> Void) {
        let (spot, slope, size) = pin
        context.at(spot.point, angle: slope, scale: Vec(size, size), draw)
    }

    func shadeBow(_ color: Color, in context: GraphicsContext) {
        pinned(context) { context in
            for side in [-1.0, 1.0] {
                context.shade(under: loop(side), color.opacity(0.9), drop: Vec(2, 4), width: 10)
                context.shade(under: tail(side), color.opacity(0.7), drop: Vec(0.8, 1.8), width: 5)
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

    /// The near half of the ribbon, or the far one, which rises behind it and shows the inside of the loop.
    private func loop(_ side: Double, far: Bool = false) -> Path {
        var loop = Path()
        loop.move(to: pt(1, -4))
        if far {
            loop.addCurve(to: pt(18, -19.5), control1: pt(5, -12), control2: pt(11, -19))
            loop.addCurve(to: pt(28, 1), control1: pt(26, -20), control2: pt(30.5, -9))
        } else {
            loop.addCurve(to: pt(20, -13), control1: pt(7, -8.5), control2: pt(13, -13.5))
            loop.addCurve(to: pt(28, 1), control1: pt(27, -12.5), control2: pt(30, -7))
        }
        loop.addCurve(to: pt(19, 11), control1: pt(26.8, 6.5), control2: pt(24, 11))
        loop.addCurve(to: pt(1, 4), control1: pt(13, 11), control2: pt(7, 8))
        loop.closeSubpath()
        return loop.applying(CGAffineTransform(rotationAngle: flap(side)).scaledBy(x: side, y: 1))
    }

    /// The one toward the middle of the head is longer; the other keeps clear of the eye.
    private func tail(_ side: Double) -> Path {
        let reach = side > 0 ? 0.82 : 1.17, turn = side > 0 ? 0.02 : 0.06
        var tail = Path()
        tail.move(to: pt(-3, 2))
        tail.addCurve(to: pt(9, 21), control1: pt(2, 8), control2: pt(3.5, 15))
        tail.addLine(to: pt(12.6, 17.8))
        tail.addLine(to: pt(18, 17.5))
        tail.addCurve(to: pt(5, 1), control1: pt(12.5, 13), control2: pt(11, 6))
        tail.closeSubpath()
        return tail.applying(CGAffineTransform(rotationAngle: flap(side) * 0.6 + side * turn).scaledBy(x: side * reach, y: reach))
    }

    private func drawTail(_ side: Double, _ satin: Material, in context: GraphicsContext) {
        context.fill(tail(side), Gradient(colors: [satin.deep.color, satin.base.mixed(with: satin.deep, 0.35).color, satin.base.color]),
                     from: pt(side * 4, 5), to: pt(side * 15, 20))
    }

    private func drawLoop(_ side: Double, _ satin: Material, in context: GraphicsContext) {
        context.fill(loop(side, far: true), Gradient(colors: [satin.deep.color, satin.deep.mixed(with: satin.base, 0.55).color]),
                     from: pt(side * 6, -4), to: pt(side * 25, -16))
        let near = loop(side), box = near.boundingRect
        context.fill(near, with: .radialGradient(
            satin.gradient, center: pt(box.midX - 4, box.minY + box.height * 0.3), startRadius: 0, endRadius: 27))
        context.inside(near) { context in
            context.glow(satin.deep.color, at: pt(side * 3, 0), 14, 12, core: 0.2)
            // A fold gathered by the knot.
            var fold = Path()
            fold.move(to: pt(side * 3, -2))
            fold.addCurve(to: pt(side * 22, 2), control1: pt(side * 9, -3), control2: pt(side * 16, -1.5))
            fold.addCurve(to: pt(side * 3, 5), control1: pt(side * 16, 2), control2: pt(side * 11, 4.5))
            context.fill(fold, Gradient(colors: [satin.deep.opacity(0.8), satin.deep.opacity(0)]), from: pt(side * 6, 0), to: pt(side * 21, 1))
            context.at(pt(side * 17, -8), angle: side * -0.15) { $0.glow(.white.opacity(0.27), at: .zero, 8, 2.6, core: 0.25) }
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
            context.glow(.white.opacity(0.27), at: pt(-2, -4.2), 3.4, 2.2, core: 0.3)
        }
    }
}
