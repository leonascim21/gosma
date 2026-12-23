import DuelCore
import SwiftUI

/// Draws a hat worn by the head: the back of it goes behind the goo, the front over it.
///
/// Fitted hats take their shape from the head itself (`frame.seat`, `frame.crown`) and are drawn in
/// slime space through `worn`. Things that merely sit on top are drawn in head space through `onHead`:
/// origin where the head tops out, y down.
struct HatArt {
    let hat: SlimeHat
    let frame: BodyFrame
    /// The goo it sits on, for shade and reflected colour. Nil when shown by itself.
    let tones: SlimeTones?
    let time: Double
    let angle: Double
    let offset: Vec

    init(_ hat: SlimeHat, frame: BodyFrame, physics: HatPhysics, tones: SlimeTones?, time: Double) {
        self.hat = hat
        self.frame = frame
        self.tones = tones
        self.time = time
        offset = physics.offset
        angle = physics.angle
    }

    /// Slime space, moved along with a hat that bounces or tips on the head.
    func worn(_ context: GraphicsContext, _ draw: (GraphicsContext) -> Void) {
        let pivot = frame.headTop
        context.at((pivot + offset).point, angle: angle - frame.headAngle * 0.8) { context in
            var context = context
            context.translateBy(x: -pivot.x, y: -pivot.y)
            draw(context)
        }
    }

    func onHead(_ context: GraphicsContext, _ draw: (GraphicsContext) -> Void) {
        context.at((frame.headTop + offset).point, angle: angle, draw)
    }

    /// 1 resting on the goo, 0 once it has left it.
    var contact: Double { 1 - smoothstep(4...26, -offset.y) }

    /// 1 on a head, 0 on a puddle, where a full-size hat would swallow the face.
    var room: Double { smoothstep(0.45...0.8, frame.stretchY) }

    /// How far down the forehead the hat reaches, in slime space. The face keeps below it.
    var brim: Double {
        switch hat {
        case .beanie: beanieCuff.lower.point(.pi / 2).y
        // Raised brows need air below the overhang.
        case .wizard: wizardFront[wizardFront.count / 2].y + 6
        case .crown: crownBand.lower.point(.pi / 2).y
        case .partyHat: partyEdge.point(.pi / 2).y
        case .bow: bowBrim
        default: frame.headTop.y + 4
        }
    }

    /// Goo that the hat pulls up out of the head, part of the body's silhouette.
    var goo: Path? { hat == .sprout ? swelling : nil }

    func drawBehind(in context: GraphicsContext) {
        switch hat {
        case .crown: worn(context, drawCrownBack)
        case .headphones: drawBand(in: context)
        default: break
        }
    }

    /// The shade a hat casts on the goo below it. `context` is clipped to the body.
    func drawContact(in context: GraphicsContext) {
        guard let tones else { return }
        let shade = tones.deep.opacity(0.75 * contact)
        // Pinned or clamped on, these never leave the goo.
        let pressed = tones.deep.opacity(0.75)
        switch hat {
        case .beanie: worn(context) { $0.shade(under: Path(beanieCuff.lower.front, closed: false), shade) }
        case .crown: worn(context) { drawCrownContact(shade, in: $0) }
        case .partyHat: worn(context) { $0.shade(under: Path(partyEdge.front, closed: false), shade) }
        case .wizard: worn(context) { $0.shade(under: Path(wizardFront, closed: false), shade, drop: Vec(2, 6), width: 20) }
        case .sprout: shadeSprout(tones, in: context)
        case .bow: shadeBow(pressed, in: context)
        case .halo: drawHaloLight(tones, in: context)
        case .headphones: shadeHeadphones(pressed, in: context)
        default: break
        }
    }

    func drawFront(in context: GraphicsContext) {
        switch hat {
        case .none: break
        case .crown: worn(context, drawCrown)
        case .partyHat: worn(context, drawPartyHat)
        case .beanie: worn(context, drawBeanie)
        case .wizard: worn(context, drawWizard)
        case .sprout: drawSprout(in: context)
        case .bow: drawBow(in: context)
        case .halo: onHead(context, drawHalo)
        case .headphones: drawCups(in: context)
        }
    }
}
