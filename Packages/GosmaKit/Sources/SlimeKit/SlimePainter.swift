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
            let outline = Path(smoothlyClosing: frame.outline)
            let hat = HatArt(slime.look.hat, frame: frame, physics: slime.hat, time: slime.time)
            hat.drawBehind(in: context)
            func drawGoo(in context: GraphicsContext) {
                drawBody(outline, in: context)
                hat.drawContact(in: context, on: outline, tones: tones)
            }
            drawGoo(in: context)
            if slime.look.hat == .none { drawCurl(in: context) }
            let face = FacePainter(slime: slime, tones: tones)
            NeckwearArt(slime.look.neckwear, frame: frame, chin: face.chin, sway: slime.hat.angle).draw(in: context, clippedTo: outline)
            face.draw(in: context)
            hat.drawFront(in: context)
            hat.drawMeniscus(in: context, repaint: drawGoo)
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
        context.glow(tones.glow.opacity(0.55 * strength), at: pt(center - half * 0.1, 7), half * 0.6 * spread, 4.5 * spread)
    }

    // MARK: Goo

    /// The little lick of goo on a bare head; the slime's signature.
    private func drawCurl(in context: GraphicsContext) {
        let sway = slime.hat.angle * 1.5 + 0.06 * sin(slime.time * 2.1)
        let squash = (frame.stretchY).clamped(to: 0.45...1.2)
        context.at((frame.headTop + Vec(1, 4)).point, angle: sway, scale: Vec(1, squash)) { context in
            var curl = Path()
            curl.move(to: pt(-27, 6))
            curl.addCurve(to: pt(-6, -10), control1: pt(-17, 1), control2: pt(-12, 0))
            curl.addCurve(to: pt(10, -18), control1: pt(-2, -18), control2: pt(4, -21))
            curl.addCurve(to: pt(11, -9), control1: pt(16, -15), control2: pt(16, -9))
            curl.addCurve(to: pt(27, 6), control1: pt(8, -4), control2: pt(17, 1))
            curl.closeSubpath()
            // Dissolves into the head, so there is no seam.
            context.fill(curl, Gradient(stops: [
                .init(color: tones.light.mixed(with: tones.base, 0.55).color, location: 0),
                .init(color: tones.light.mixed(with: tones.base, 0.08).color, location: 0.8),
                .init(color: tones.light.opacity(0), location: 1),
            ]), from: pt(0, -18), to: pt(0, 2.5))
            var shine = Path()
            shine.move(to: pt(-1.5, -9.5))
            shine.addQuadCurve(to: pt(6, -15.5), control: pt(1, -14.5))
            context.line(shine, .white.opacity(0.85), 2.4)
        }
    }

    private func drawBody(_ outline: Path, in context: GraphicsContext) {
        let top = bounds.min.y, bottom = bounds.max.y, height = bottom - top
        let left = bounds.min.x, right = bounds.max.x, width = right - left, middle = (left + right) / 2

        let slant = height * 0.08
        context.fill(outline, tones.bodyGradient, from: pt(middle - slant, top), to: pt(middle + slant, bottom))

        context.inside(outline) { context in
            drawRim(outline, in: context)
            // Light gathered at the bottom after crossing the body.
            context.glow(tones.glow.opacity(0.85), at: pt(middle + width * 0.10, bottom - height * 0.05), width * 0.42, height * 0.30)
            context.glow(tones.glow.opacity(0.5), at: pt(right - width * 0.16, bottom - height * 0.22), width * 0.16, height * 0.22)
            // Broad sheen from the upper left.
            context.glow(.white.opacity(0.5), at: pt(middle - width * 0.17, top + height * 0.2), width * 0.27, height * 0.27)

            drawBubbles(in: context)
            drawHighlights(in: context)
            // Reflected light along the lower right rim.
            context.stroke(outline, with: .linearGradient(
                Gradient(stops: [
                    .init(color: .white.opacity(0), location: 0.55),
                    .init(color: .white.opacity(0.6), location: 0.78),
                    .init(color: .white.opacity(0.1), location: 1),
                ]), startPoint: pt(left, top), endPoint: pt(right, bottom)
            ), lineWidth: 3.6)
        }
    }

    /// Thickness: the goo is denser where we look through its edge.
    private func drawRim(_ outline: Path, in context: GraphicsContext) {
        let top = bounds.min.y, height = bounds.max.y - top, middle = (bounds.min.x + bounds.max.x) / 2
        func shading(_ opacity: Double) -> GraphicsContext.Shading {
            .linearGradient(
                Gradient(colors: [tones.deep.opacity(opacity * 0.15), tones.deep.opacity(opacity)]),
                startPoint: pt(middle - height * 0.3, top), endPoint: pt(middle + height * 0.2, top + height * 0.7))
        }
        guard !isPoster else {
            var context = context
            context.addFilter(.blur(radius: 48))
            return context.stroke(outline, with: shading(0.6), lineWidth: 16)
        }
        // Stacked strokes look the same as a blur at screen size and cost far less.
        for width in stride(from: 32.0, through: 4, by: -4) { context.stroke(outline, with: shading(0.055), lineWidth: width) }
    }

    /// Crisp window-light reflections: what makes it read as wet.
    private func drawHighlights(in context: GraphicsContext) {
        let scale = Vec(frame.stretchX.clamped(to: 0.6...1.5), frame.stretchY.clamped(to: 0.4...1.3))
        context.at(frame.map(Vec(-35, -79)).point, angle: frame.tilt, scale: scale) { context in
            var shine = Path()
            shine.move(to: pt(-11, 13))
            shine.addCurve(to: pt(9, -11), control1: pt(-12, 1), control2: pt(-3, -10))
            shine.addCurve(to: pt(13, -5), control1: pt(15, -12), control2: pt(17, -7))
            shine.addCurve(to: pt(-4, 13), control1: pt(4, -2), control2: pt(-2, 4))
            shine.addCurve(to: pt(-11, 13), control1: pt(-5, 18), control2: pt(-11, 18))
            context.fill(shine, from: .white, to: .white.opacity(0.72), y: -11, 18)
            context.fill(Path(ellipseAt: pt(-11, 24), 3.1, 3.7), with: .color(.white.opacity(0.85)))
        }
        context.at(frame.map(Vec(-64, -14)).point, angle: frame.tilt - 0.5, scale: scale) { context in
            context.fill(Path(ellipseAt: .zero, 7, 2.3), with: .color(.white.opacity(0.7)))
        }
    }

    private func drawBubbles(in context: GraphicsContext) {
        for index in 0..<7 {
            let salt = Double(index) + slime.seed * 13
            let period = 5 + hash01(salt, 1) * 5
            let phase = (slime.time / period + hash01(salt, 2)).truncatingRemainder(dividingBy: 1)
            let side = index.isMultiple(of: 2) ? 1.0 : -1
            let spot = Vec(side * (14 + hash01(salt, 3) * 40) + 2.5 * sin(slime.time * 1.3 + salt), mix(0, -34, phase))
            let radius = 1.3 + hash01(salt, 4) * 2.4
            let fade = smoothstep(0...0.12, phase) * (1 - smoothstep(0.8...1, phase))
            let center = frame.map(spot).point
            let bubble = Path(ellipseAt: center, radius, radius)
            context.fill(bubble, with: .color(tones.light.opacity(0.35 * fade)))
            context.stroke(bubble, with: .color(.white.opacity(0.6 * fade)), lineWidth: 0.7)
            context.fill(Path(ellipseAt: pt(center.x - radius * 0.35, center.y - radius * 0.35), radius * 0.3, radius * 0.3),
                         with: .color(.white.opacity(0.9 * fade)))
        }
    }
}
