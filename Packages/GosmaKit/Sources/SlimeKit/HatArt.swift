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
    private let offset: Vec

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

    /// How far down the forehead the hat reaches, in slime space. The face keeps below it.
    var brim: Double {
        switch hat {
        case .beanie: beanieCuff.lower.point(.pi / 2).y
        case .wizard: frame.headTop.y + 16
        case .crown, .partyHat: frame.headTop.y + 11
        case .bow: frame.headTop.y + 17
        default: frame.headTop.y + 4
        }
    }

    func drawBehind(in context: GraphicsContext) {
        switch hat {
        case .crown: onHead(context, drawCrownBack)
        case .wizard: onHead(context, drawBrim)
        case .headphones: onHead(context, drawBand)
        default: break
        }
    }

    /// The shade a hat casts on the goo below it. `context` is clipped to the body.
    func drawContact(in context: GraphicsContext) {
        guard let tones, contact > 0 else { return }
        let shade = tones.deep.opacity(0.75 * contact)
        switch hat {
        case .beanie: worn(context) { $0.shade(under: Path(beanieCuff.lower.front, closed: false), shade) }
        default: break
        }
    }

    func drawFront(in context: GraphicsContext) {
        switch hat {
        case .none: break
        case .sprout: onHead(context, drawSprout)
        case .crown: onHead(context, drawCrown)
        case .partyHat: onHead(context, drawPartyHat)
        case .beanie: worn(context, drawBeanie)
        case .wizard: onHead(context, drawWizard)
        case .bow: onHead(context, drawBow)
        case .halo: onHead(context, drawHalo)
        case .headphones: onHead(context, drawCups)
        }
    }
}
