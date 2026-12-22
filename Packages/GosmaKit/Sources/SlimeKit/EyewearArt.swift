import DuelCore
import SwiftUI

/// Draws eyewear in face space: origin between the eyes, already tilted with the body.
struct EyewearArt {
    private let eyewear: SlimeEyewear
    private let facing: Double

    init(_ eyewear: SlimeEyewear, facing: Double) {
        self.eyewear = eyewear
        self.facing = facing
    }

    private let eye = FacePainter.eyeSpacing

    /// - scale: distortion of the face; glass and metal undo part of it so lenses stay lenses.
    func draw(in context: GraphicsContext, scale: Vec = Vec(1, 1)) {
        let relief = Vec(1, (scale.x / scale.y).clamped(to: 0.8...1.35))
        context.at(.zero, scale: relief) { context in
            switch eyewear {
            case .none: break
            case .roundGlasses: drawRound(in: context)
            case .sunglasses: drawSunglasses(in: context)
            case .heartGlasses: drawHearts(in: context)
            case .monocle: drawMonocle(in: context)
            case .eyepatch: drawEyepatch(in: context)
            }
        }
    }

    /// Temples that disappear into the goo.
    private func drawTemples(from x: Double, _ color: Tone, in context: GraphicsContext) {
        for side in [-1.0, 1.0] {
            let near = pt(side * x, -3), far = pt(side * (x + 13), -5)
            context.stroke(Path([near, far], closed: false), with: .linearGradient(
                Gradient(colors: [color.color, color.opacity(0)]), startPoint: near, endPoint: far
            ), style: StrokeStyle(lineWidth: 3.6, lineCap: .round))
        }
    }

    private func drawRound(in context: GraphicsContext) {
        let radius = 16.0, frame = Material.cocoa
        drawTemples(from: eye + radius, frame.base, in: context)
        var bridge = Path()
        bridge.move(to: pt(-(eye - radius + 1), -3))
        bridge.addQuadCurve(to: pt(eye - radius + 1, -3), control: pt(0, -9))
        context.line(bridge, frame.base.color, 3.6)
        for side in [-1.0, 1.0] {
            let lens = Path(ellipseAt: pt(side * eye, 0), radius, radius)
            context.fill(lens, with: .color(.white.opacity(0.16)))
            context.inside(lens) { context in
                context.fill(Path([pt(side * eye - 3, -18), pt(side * eye + 5, -18), pt(side * eye - 9, 18), pt(side * eye - 17, 18)]),
                             with: .color(.white.opacity(0.26)))
            }
            context.stroke(lens, with: .linearGradient(frame.gradient, startPoint: pt(side * eye - 10, -16), endPoint: pt(side * eye + 8, 14)), lineWidth: 4)
        }
    }

    private func drawSunglasses(in context: GraphicsContext) {
        drawTemples(from: eye + 15, Material.coal.base, in: context)
        context.line(Path([pt(-7, -6), pt(7, -6)], closed: false), Material.coal.base.color, 5)
        for side in [-1.0, 1.0] {
            context.at(pt(side * eye, 0), scale: Vec(side, 1)) { context in
                var lens = Path()
                lens.move(to: pt(-15, -10))
                lens.addQuadCurve(to: pt(18, -12.5), control: pt(2, -13))
                lens.addCurve(to: pt(2, 13), control1: pt(19, 4), control2: pt(14, 13))
                lens.addCurve(to: pt(-15, -10), control1: pt(-11, 13), control2: pt(-15, 3))
                context.solid(lens, .coal, rim: 2.2)
            }
            var glare = Path([pt(side * eye - 2, -14), pt(side * eye + 4, -14), pt(side * eye - 8, 12), pt(side * eye - 14, 12)])
            glare.addPath(Path([pt(side * eye + 7, -14), pt(side * eye + 9.5, -14), pt(side * eye - 2.5, 12), pt(side * eye - 5, 12)]))
            context.inside(Path(roundedRect: CGRect(x: side * eye - 12, y: -8.5, width: 24, height: 15), cornerRadius: 7)) {
                $0.fill(glare, from: .white.opacity(0.75), to: .white.opacity(0.1), y: -9, 8)
            }
        }
    }

    private func drawHearts(in context: GraphicsContext) {
        drawTemples(from: eye + 14, Material.rose.deep, in: context)
        context.line(Path([pt(-6, -4), pt(6, -4)], closed: false), Material.rose.deep.color, 4)
        for side in [-1.0, 1.0] {
            let center = pt(side * eye, 1)
            let lens = Path.heart(at: center, 16)
            context.fill(lens, from: Tone(1, 0.55, 0.72).opacity(0.62), to: Tone(1, 0.18, 0.44).opacity(0.72), y: -14, 16)
            context.stroke(lens, with: .linearGradient(Material.rose.gradient, startPoint: pt(center.x - 8, -14), endPoint: pt(center.x + 6, 16)),
                           style: StrokeStyle(lineWidth: 3.6, lineJoin: .round))
            context.at(pt(center.x - 8, -6.5), angle: -0.6) { $0.fill(Path(ellipseAt: .zero, 3.8, 2.1), with: .color(.white.opacity(0.95))) }
        }
    }

    private func drawMonocle(in context: GraphicsContext) {
        let center = pt(eye, 0), radius = 16.0
        var chain = Path()
        chain.move(to: pt(eye + 12, 9))
        chain.addCurve(to: pt(eye + 23, 31), control1: pt(eye + 12, 26), control2: pt(eye + 20, 34))
        context.stroke(chain, with: .color(Material.gold.deep.color), style: StrokeStyle(lineWidth: 2.6, lineCap: .round, dash: [0.1, 3.6]))
        context.stroke(chain, with: .color(Material.gold.light.color), style: StrokeStyle(lineWidth: 1.3, lineCap: .round, dash: [0.1, 3.6]))
        let lens = Path(ellipseAt: center, radius, radius)
        context.fill(lens, with: .color(.white.opacity(0.2)))
        context.inside(lens) {
            $0.fill(Path([pt(eye - 2, -18), pt(eye + 6, -18), pt(eye - 8, 18), pt(eye - 16, 18)]), with: .color(.white.opacity(0.3)))
        }
        context.stroke(lens, with: .color(Material.gold.deep.color), lineWidth: 5)
        context.stroke(lens, with: .linearGradient(Material.gold.gradient, startPoint: pt(eye - 10, -15), endPoint: pt(eye + 9, 14)), lineWidth: 3.8)
    }

    private func drawEyepatch(in context: GraphicsContext) {
        let coal = Material.coal
        var strap = Path()
        strap.move(to: pt(-46, 6))
        strap.addQuadCurve(to: pt(44, -21), control: pt(-14, -9))
        context.stroke(strap, with: .linearGradient(
            Gradient(stops: [
                .init(color: coal.base.opacity(0), location: 0), .init(color: coal.base.color, location: 0.14),
                .init(color: coal.base.color, location: 0.86), .init(color: coal.base.opacity(0), location: 1),
            ]), startPoint: pt(-46, 6), endPoint: pt(44, -21)
        ), lineWidth: 3.4)
        context.at(pt(-eye, 0)) { context in
            var patch = Path()
            patch.move(to: pt(-14, -7))
            patch.addQuadCurve(to: pt(14, -11), control: pt(0, -16))
            patch.addCurve(to: pt(1, 15), control1: pt(16, 4), control2: pt(10, 14))
            patch.addCurve(to: pt(-14, -7), control1: pt(-9, 15), control2: pt(-15, 5))
            context.solid(patch, coal, rim: 1.6)
            context.fill(.heart(at: pt(0.3, -0.4), 5), with: .color(Material.rose.light.color))
        }
    }
}
