import DuelCore
import SwiftUI

/// Paints the face and whatever is worn on it, riding the deformed body.
struct FacePainter {
    let slime: SlimeCharacter
    let tones: SlimeTones
    let hat: HatArt

    private var expression: Expression { slime.face.expression }
    private var gaze: Vec { slime.face.gaze }

    static let eyeSpacing = 22.0

    /// Features keep more of their shape than the goo around them.
    private var scale: Vec {
        Vec(slime.frame.stretchX.clamped(to: 0.4...1.8).squareRoot(), pow(slime.frame.stretchY.clamped(to: 0.2...1.8), 0.45))
    }

    /// Glass and metal undo part of the distortion, so lenses stay lenses.
    private var relief: Vec { Vec(1, (scale.x / scale.y).clamped(to: 0.8...1.35)) }
    private var rigid: Vec { scale * relief }

    private var origin: Vec {
        let frame = slime.frame
        var origin = frame.map(Vec(slime.facing * 9, -55))
        // The face makes way for the hat.
        origin.y = max(origin.y, min(hat.brim + max(max(12, browReach) * scale.y, lensReach * rigid.y), -17))
        return origin
    }

    private var browReach: Double { 12 + (7 + browRoom * 1.4) * expression.brow }
    /// Brows rise above whatever covers the eyes.
    private var browRoom: Double {
        switch slime.look.eyewear {
        case .none: 0
        case .sunglasses: 5
        default: 8
        }
    }
    private var lensReach: Double {
        switch slime.look.eyewear {
        case .roundGlasses, .monocle, .heartGlasses: 20
        case .sunglasses, .eyepatch: 16
        case .none: 0
        }
    }

    /// The mouth makes way for the lower rims.
    private var mouthRoom: Double {
        switch slime.look.eyewear {
        case .roundGlasses, .monocle, .heartGlasses: 2.6
        default: 0
        }
    }

    /// Where the mouth ends, in slime space.
    var chin: Double { origin.y + (19 + mouthRoom + 9 * expression.mouthOpen) * scale.y }

    func draw(in context: GraphicsContext) {
        let origin = origin, scale = scale, relief = relief, rigid = rigid, angle = slime.frame.tilt * 0.9
        let head = HeadFit(outline: slime.frame.outline.map { ($0 - origin).rotated(by: -angle) / rigid }, tones: tones)
        let eyewear = EyewearArt(slime.look.eyewear, facing: slime.facing, head: head)
        context.at(origin.point, angle: angle, scale: scale) { context in
            drawCheeks(in: context)
            context.at(.zero, scale: relief) { eyewear.drawContact(in: $0) }
            let hidden = hiddenEyes
            for side in [-1.0, 1.0] where !hidden.contains(side) { drawEye(side, in: context) }
            drawMouth(in: context)
            // The eyepatch strap runs where the open eye's brow would be.
            for side in slime.look.eyewear == .eyepatch ? [-1.0] : [-1.0, 1.0] { drawBrow(side, in: context) }
            context.at(.zero, scale: relief) { eyewear.draw(in: $0) }
            drawSweat(in: context)
        }
    }

    /// The far eye is a touch smaller and closer in when the slime turns.
    private func eyePlacement(_ side: Double) -> (center: Vec, size: Double) {
        let far = side * slime.facing < 0
        let center = Vec(side * Self.eyeSpacing * (1 - 0.05 * abs(slime.facing)), 0)
        return (center, far ? 0.95 : 1)
    }

    private var hiddenEyes: Set<Double> {
        switch slime.look.eyewear {
        case .sunglasses: [-1, 1]
        case .eyepatch: [-1]
        default: []
        }
    }

    // MARK: Eyes

    private func drawEye(_ side: Double, in context: GraphicsContext) {
        let (center, size) = eyePlacement(side)
        let drift = expression.eyes == .open ? Vec(gaze.x * 3.4, gaze.y * 3) : .zero
        let open = slime.face.openness
        context.at((center + drift).point, scale: Vec(size, size) * expression.eyeScale) { context in
            switch expression.eyes {
            case .open: drawOpenEye(side, openness: open, in: context)
            case .joy: drawJoy(openness: open, in: context)
            case .squeezed: drawSqueezed(side, openness: open, in: context)
            case .dizzy: drawDizzy(side, openness: open, in: context)
            }
        }
    }

    private func drawOpenEye(_ side: Double, openness: Double, in context: GraphicsContext) {
        let rx = 8.6, ry = 11.4
        guard openness > 0.18 else {
            var lid = Path()
            lid.move(to: pt(-rx, 1.5))
            lid.addQuadCurve(to: pt(rx, 1.5), control: pt(0, 5.5))
            return context.line(lid, tones.ink.color, 3)
        }
        context.at(.zero, scale: Vec(1 + (1 - openness) * 0.12, openness)) { context in
            var context = context
            if expression.lid > 0.01 {
                // A heavy lid that falls toward the nose.
                let middle = -ry + expression.lid * ry * 0.9, slant = expression.lidSlant * side * -rx
                context.clip(to: Path([pt(-14, middle - slant * 1.8), pt(14, middle + slant * 1.8), pt(14, 20), pt(-14, 20)]))
            }
            let eye = Path(ellipseAt: .zero, rx, ry)
            context.fill(eye, from: tones.ink.color, to: tones.ink.mixed(with: tones.deep, 0.55).color, y: -ry * 0.1, ry * 1.15)
            context.inside(eye) { context in
                context.glow(tones.glow.opacity(0.55), at: pt(gaze.x, ry * 0.75), rx * 0.8, ry * 0.45)
            }
            let shine = Vec(-2.6 + gaze.x * 1.3, -4.4 + gaze.y * 1.3)
            context.fill(Path(ellipseAt: shine.point, 3.5, 4.2), with: .color(.white))
        }
    }

    private func drawJoy(openness: Double, in context: GraphicsContext) {
        var arc = Path()
        arc.move(to: pt(-7.8, 3.6))
        arc.addCurve(to: pt(7.8, 3.6), control1: pt(-5.6, -8.5 * openness), control2: pt(5.6, -8.5 * openness))
        context.line(arc, tones.ink.color, 4.2)
    }

    private func drawSqueezed(_ side: Double, openness: Double, in context: GraphicsContext) {
        let spread = 6.2 * openness
        context.line(
            Path([pt(side * 6.4, -spread), pt(side * -5.4, 0.4), pt(side * 6.4, spread)], closed: false),
            tones.ink.color, 4.2)
    }

    private func drawDizzy(_ side: Double, openness: Double, in context: GraphicsContext) {
        var spiral = Path()
        for step in 0...34 {
            let t = Double(step) / 34
            let angle = side * (t * 4.6 * .pi + slime.time * 3.2)
            let point = Vec.polar(0.6 + 8.6 * t, angle)
            let spot = pt(point.x, point.y * openness)
            if step == 0 { spiral.move(to: spot) } else { spiral.addLine(to: spot) }
        }
        context.line(spiral, tones.ink.color, 2.7)
    }

    private func drawBrow(_ side: Double, in context: GraphicsContext) {
        guard expression.brow > 0.02 else { return }
        let (center, _) = eyePlacement(side)
        let origin = center + Vec(gaze.x * 2, -15.5 - browRoom - expression.browLift + gaze.y * 1.5)
        context.at(origin.point, angle: side * -expression.browSlant) { context in
            var brow = Path()
            brow.move(to: pt(-6.5, 0.8))
            brow.addQuadCurve(to: pt(6.5, 0.8), control: pt(0, -2))
            context.line(brow, tones.ink.opacity(expression.brow), 3.6)
        }
    }

    // MARK: Cheeks and sweat

    private func drawCheeks(in context: GraphicsContext) {
        for side in [-1.0, 1.0] {
            let center = pt(side * 36 - slime.facing * 1.5, 13)
            context.glow(tones.cheek.opacity(0.9 * expression.blush), at: center, 10, 6.2, core: 0.25)
        }
    }

    private func drawSweat(in context: GraphicsContext) {
        guard expression.sweat > 0.05 else { return }
        let phase = (slime.time / 1.7).truncatingRemainder(dividingBy: 1)
        let fade = smoothstep(0...0.15, phase) * (1 - smoothstep(0.75...1, phase)) * expression.sweat
        let side = slime.facing > 0 ? -1.0 : 1.0
        context.at(pt(side * (42 + 5 * phase), -20 + 20 * phase * phase), angle: side * -0.25) { context in
            var drop = Path()
            drop.move(to: pt(0, -8))
            drop.addCurve(to: pt(0, 6), control1: pt(3, -3), control2: pt(8, 6))
            drop.addCurve(to: pt(0, -8), control1: pt(-8, 6), control2: pt(-3, -3))
            context.fill(drop, from: Color(red: 0.86, green: 0.97, blue: 1).opacity(fade),
                         to: Color(red: 0.42, green: 0.78, blue: 1).opacity(fade), y: -8, 6)
            context.stroke(drop, with: .color(.white.opacity(0.9 * fade)), lineWidth: 1)
            context.fill(Path(ellipseAt: pt(-1.6, 1.5), 1.1, 1.7), with: .color(.white.opacity(fade)))
        }
    }

    // MARK: Mouth

    private func drawMouth(in context: GraphicsContext) {
        let width = expression.mouthWidth, open = expression.mouthOpen
        context.at(pt(gaze.x * 2 + slime.facing, 13 + mouthRoom + gaze.y * 1.5)) { context in
            let corner = -expression.smile * 1.6
            let sag = expression.smile * 5.4
            let ripple = expression.wave * 3.2
            var lip = Path()
            lip.move(to: pt(-width, corner))
            lip.addCurve(to: pt(width, corner), control1: pt(-width * 0.35, corner + sag * 1.25 - ripple * 1.6),
                         control2: pt(width * 0.35, corner + sag * 1.25 + ripple * 1.6))
            guard open > 0.08 else {
                context.line(lip, tones.ink.color, 3.2)
                return drawTooth(at: pt(width * 0.36, corner + sag * 0.72), in: context)
            }
            var mouth = lip
            let depth = 5 + open * 11.5 + max(sag, 0) * 0.6
            mouth.addCurve(to: pt(-width, corner), control1: pt(width * 0.92, corner + depth * 1.15),
                           control2: pt(-width * 0.92, corner + depth * 1.15))
            mouth.closeSubpath()
            context.fill(mouth, with: .color(tones.ink.color))
            context.inside(mouth) { context in
                let floor = corner + depth * 0.86
                context.glow(Color(red: 1, green: 0.42, blue: 0.5).opacity(expression.tongue),
                             at: pt(0, floor + 1), width * 0.72, depth * 0.42, core: 0.8)
            }
            context.line(mouth, tones.ink.color, 2.4)
            if expression.eyes == .dizzy { drawLollingTongue(at: pt(width * 0.25, corner + depth * 0.5), in: context) }
            drawTooth(at: pt(width * 0.42, corner + sag * 0.66), in: context)
        }
    }

    private func drawLollingTongue(at root: CGPoint, in context: GraphicsContext) {
        context.at(root, angle: -0.2 + 0.06 * sin(slime.time * 2)) { context in
            let tongue = Path(roundedRect: CGRect(x: -5, y: -2, width: 10, height: 15), cornerRadius: 5)
            context.fill(tongue, from: Tone(1, 0.36, 0.46).color, to: Tone(1, 0.56, 0.62).color, y: -2, 13)
            context.line(Path([pt(0, 0), pt(0, 7)], closed: false), Tone(0.82, 0.18, 0.32).color, 1.4)
        }
    }

    /// One tiny crooked tooth.
    private func drawTooth(at spot: CGPoint, in context: GraphicsContext) {
        guard expression.tooth > 0.05 else { return }
        context.at(spot, scale: Vec(1, expression.tooth)) { context in
            var tooth = Path()
            tooth.move(to: pt(-2.6, 0))
            tooth.addQuadCurve(to: pt(0.4, 5), control: pt(-2.2, 4.2))
            tooth.addQuadCurve(to: pt(2.6, -0.6), control: pt(2.4, 3.6))
            tooth.closeSubpath()
            context.fill(tooth, with: .color(.white))
        }
    }
}
