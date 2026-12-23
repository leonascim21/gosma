import DuelCore
import SwiftUI

/// Paints a `SlimeCharacter`. The context's origin is the floor point below the slime's home,
/// one unit per slime unit.
struct SlimePainter {
    let slime: SlimeCharacter
    private let tones: SlimeTones
    private let frame: BodyFrame
    private let bounds: (min: Vec, max: Vec)

    init(_ slime: SlimeCharacter) {
        self.slime = slime
        tones = slime.look.color.tones
        frame = slime.frame
        bounds = slime.frame.bounds
    }

    func draw(in context: GraphicsContext) {
        drawShadow(in: context)
        context.at(slime.root.point, scale: Vec(slime.size, slime.size)) { context in
            let hat = HatArt(slime.look.hat, frame: frame, physics: slime.hat, tones: tones, time: slime.time)
            // One silhouette, so the light runs over the body and what rises from it without a seam.
            // They turn the same way, so overlapping them fills and clips like a real union, for free.
            var outline = Path(smoothlyClosing: frame.outline)
            if let bump = slime.look.hat == .none ? curl : hat.goo { outline.addPath(bump) }
            hat.drawBehind(in: context)
            drawBody(outline, in: context)
            context.inside(outline) { hat.drawContact(in: $0) }
            let face = FacePainter(slime: slime, tones: tones, hat: hat)
            NeckwearArt(slime.look.neckwear, frame: frame, tones: tones, chin: face.chin, facing: slime.facing, sway: slime.hat.angle)
                .draw(in: context, on: outline)
            face.draw(in: context)
            hat.drawFront(in: context)
        }
    }

    // MARK: Floor

    private func drawShadow(in context: GraphicsContext) {
        let height = (-slime.root.y / 130).clamped(to: 0...1)
        let half = (bounds.max.x - bounds.min.x) / 2 * slime.size
        let center = slime.root.x + (bounds.max.x + bounds.min.x) / 2 * slime.size
        context.glow(tones.deep.opacity(0.2 * mix(1, 0.6, height)), at: pt(center, 5), half * mix(1.04, 0.72, height), 8 * mix(1, 0.72, height), core: 0.5)
    }

    // MARK: Goo

    /// The little lick of goo on a bare head, the slime's signature.
    private var curl: Path {
        var curl = Path()
        curl.move(to: pt(-25, 9))
        curl.addCurve(to: pt(-6, -11), control1: pt(-17, 2), control2: pt(-11, -1))
        curl.addCurve(to: pt(9, -19), control1: pt(-2, -19), control2: pt(4, -22))
        curl.addCurve(to: pt(10, -9.5), control1: pt(15, -16), control2: pt(15, -10))
        curl.addCurve(to: pt(25, 9), control1: pt(7, -4), control2: pt(14, 1.5))
        curl.closeSubpath()
        let sway = slime.hat.angle * 1.5 + 0.06 * sin(slime.time * 2.1), base = frame.headTop + Vec(0, 3)
        return curl.applying(CGAffineTransform(translationX: base.x, y: base.y).rotated(by: sway)
            .scaledBy(x: 1, y: frame.stretchY.clamped(to: 0.45...1.2)))
    }

    /// Almost flat: one quiet turn of colour from top to bottom, and a small glint to say it is wet.
    private func drawBody(_ outline: Path, in context: GraphicsContext) {
        let middle = (bounds.min.x + bounds.max.x) / 2
        context.fill(outline, tones.bodyGradient, from: pt(middle, bounds.min.y), to: pt(middle, bounds.max.y))
        let scale = Vec(frame.stretchX.clamped(to: 0.6...1.5), frame.stretchY.clamped(to: 0.4...1.3))
        context.at(frame.map(Vec(-38, -73)).point, angle: frame.tilt, scale: scale) { context in
            var glint = Path()
            glint.move(to: pt(-5, 6))
            glint.addQuadCurve(to: pt(6, -7), control: pt(-2.5, -2))
            context.line(glint, .white.opacity(0.38), 5)
        }
    }
}
