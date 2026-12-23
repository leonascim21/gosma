import DuelCore
import SwiftUI

/// A single accessory by itself, for picker cells. `none` draws nothing.
public struct AccessoryIcon: View {
    private enum Item {
        case hat(SlimeHat), eyewear(SlimeEyewear), neckwear(SlimeNeckwear)
    }

    private let item: Item

    public init(hat: SlimeHat) { item = .hat(hat) }
    public init(eyewear: SlimeEyewear) { item = .eyewear(eyewear) }
    public init(neckwear: SlimeNeckwear) { item = .neckwear(neckwear) }

    public var body: some View {
        Canvas { context, size in
            guard let room else { return }
            let scale = min(size.width / room.width, size.height / room.height)
            context.translateBy(x: size.width / 2, y: size.height / 2)
            context.scaleBy(x: scale, y: scale)
            context.translateBy(x: -room.midX, y: -room.midY)
            draw(in: context)
        }
        .accessibilityElement()
        .accessibilityLabel(name)
    }

    private func draw(in context: GraphicsContext) {
        let frame = BodyFrame.resting
        switch item {
        case .hat(let hat):
            // On a slimmer head the cups come out larger.
            let head = hat == .headphones ? BodyFrame(outline: frame.outline.map { $0 * Vec(0.78, 1) }) : frame
            let art = HatArt(hat, frame: head, physics: HatPhysics(), tones: nil, time: 0)
            art.drawBehind(in: context)
            art.drawFront(in: context)
        case .eyewear(let eyewear):
            EyewearArt(eyewear, facing: 0, head: .alone).draw(in: context)
        case .neckwear(let neckwear):
            // Fitted to a slimmer neck, so the pendant doesn't end up tiny in a small cell.
            let slim = BodyFrame(outline: frame.outline.map { $0 * Vec(0.55, 1) })
            NeckwearArt(neckwear, frame: slim, tones: nil).draw(in: context, on: nil)
        }
    }

    private var name: String {
        switch item {
        case .hat(let hat): hat.spokenName ?? "no hat"
        case .eyewear(let eyewear): eyewear.spokenName ?? "no eyewear"
        case .neckwear(let neckwear): neckwear.spokenName ?? "no neckwear"
        }
    }

    /// What each drawing occupies in its own space, with a little air around it.
    private var room: CGRect? {
        switch item {
        case .hat(.none), .eyewear(.none), .neckwear(.none): nil
        case .hat(.crown): CGRect(x: -56, y: -136, width: 112, height: 64)
        case .hat(.partyHat): CGRect(x: -42, y: -167, width: 92, height: 92)
        case .hat(.sprout): CGRect(x: -27, y: -145, width: 68, height: 56)
        case .hat(.beanie): CGRect(x: -52, y: -142, width: 104, height: 76)
        case .hat(.wizard): CGRect(x: -66, y: -154, width: 132, height: 88)
        case .hat(.bow): CGRect(x: -9, y: -124, width: 68, height: 60)
        case .hat(.halo): CGRect(x: -46, y: -152, width: 92, height: 54)
        case .eyewear(.monocle): CGRect(x: 0, y: -23, width: 60, height: 58)
        case .eyewear(.eyepatch): CGRect(x: -48, y: -36, width: 92, height: 56)
        case .eyewear: CGRect(x: -54, y: -26, width: 108, height: 50)
        case .neckwear(.bowtie): CGRect(x: -41, y: -52, width: 82, height: 44)
        case .neckwear(.scarf): CGRect(x: -48, y: -62, width: 96, height: 80)
        case .neckwear(.medal): CGRect(x: -41, y: -63, width: 82, height: 76)
        case .neckwear(.bell): CGRect(x: -43, y: -52, width: 86, height: 50)
        case .hat(.headphones): CGRect(x: -72, y: -117, width: 144, height: 90)
        }
    }
}
