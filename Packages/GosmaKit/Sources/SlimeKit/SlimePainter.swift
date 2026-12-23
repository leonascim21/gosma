import DuelCore
import SwiftUI

/// Paints a `SlimeCharacter`. The context's origin is the floor point below the slime's home,
/// one unit per slime unit.
struct SlimePainter {
    let slime: SlimeCharacter
    /// Large stills like the app icon can afford a real blur.
    private let isPoster: Bool
    private let tones: SlimeTones
    private let frame: BodyFrame
    private let bounds: (min: Vec, max: Vec)

    init(_ slime: SlimeCharacter, isPoster: Bool = false) {
        self.slime = slime
        self.isPoster = isPoster
        tones = slime.look.color.tones
        frame = slime.frame
        bounds = slime.frame.bounds
    }

    func draw(in context: GraphicsContext) {
        drawShadow(in: context)
        context.at(slime.root.point, scale: Vec(slime.size, slime.size)) { context in
            let head = Path(smoothlyClosing: frame.outline)
            let hat = HatArt(slime.look.hat, frame: frame, physics: slime.hat, tones: tones, time: slime.time)
            // One silhouette, so the light runs over the body and what rises from it without a seam.
            let outline = (slime.look.hat == .none ? curl : hat.goo).map { head.union($0) } ?? head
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

    /// Light passing through the jelly tints its own shadow.
    private func drawShadow(in context: GraphicsContext) {
        let height = (-slime.root.y / 130).clamped(to: 0...1)
        let half = (bounds.max.x - bounds.min.x) / 2 * slime.size
        let center = slime.root.x + (bounds.max.x + bounds.min.x) / 2 * slime.size
        let strength = mix(1, 0.35, height), spread = mix(1, 0.72, height)
        context.glow(tones.deep.opacity(0.30 * strength), at: pt(center + 3, 5), half * 1.16 * spread, 13 * spread, core: 0.35)
        context.glow(tones.deep.opacity(0.34 * strength), at: pt(center, 4), half * 0.96 * spread, 7 * spread, core: 0.5)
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

    private func drawBody(_ outline: Path, in context: GraphicsContext) {
        let top = bounds.min.y, bottom = bounds.max.y, height = bottom - top
        let left = bounds.min.x, right = bounds.max.x, width = right - left, middle = (left + right) / 2

        // One big, soft light from the upper left.
        context.fill(outline, with: .radialGradient(
            tones.bodyGradient, center: pt(middle - width * 0.16, top + height * 0.12),
            startRadius: 0, endRadius: max(height, width * 0.62) * 1.12))
        context.inside(outline) { context in
            // Goo is denser through its far edge, and lit from below where the light comes out again.
            context.soften(38, steps: isPoster ? 40 : 14) { context, width, share in
                context.stroke(outline.offsetBy(dx: -5, dy: -5), with: .color(tones.deep.opacity(0.42 * share)), lineWidth: width)
            }
            context.glow(tones.glow.opacity(0.7), at: pt(middle + width * 0.06, bottom), width * 0.44, height * 0.34)
            drawHighlight(in: context)
        }
    }

    /// The one reflection that makes it read as wet.
    private func drawHighlight(in context: GraphicsContext) {
        let scale = Vec(frame.stretchX.clamped(to: 0.6...1.5), frame.stretchY.clamped(to: 0.4...1.3))
        context.at(frame.map(Vec(-37, -73)).point, angle: frame.tilt, scale: scale) { context in
            var shine = Path()
            shine.move(to: pt(-10, 10))
            shine.addCurve(to: pt(11, -14), control1: pt(-8, 0), control2: pt(0, -10))
            context.stroke(shine, with: .linearGradient(
                Gradient(colors: [.white.opacity(0.95), .white.opacity(0.7)]), startPoint: pt(8, -14), endPoint: pt(-10, 10)
            ), style: StrokeStyle(lineWidth: 8, lineCap: .round))
        }
    }
}
