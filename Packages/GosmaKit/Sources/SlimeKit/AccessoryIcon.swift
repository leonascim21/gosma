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
            EyewearArt(eyewear, facing: 0).draw(in: context)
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
        case .hat(.sprout): CGRect(x: -27, y: -145, width: 68, height: 56)
        case .hat(.crown): CGRect(x: -36, y: -134, width: 72, height: 50)
        case .hat(.partyHat): CGRect(x: -40, y: -162, width: 84, height: 78)
        case .hat(.beanie): CGRect(x: -52, y: -142, width: 104, height: 76)
        case .hat(.wizard): CGRect(x: -50, y: -158, width: 100, height: 80)
        case .hat(.bow): CGRect(x: -9, y: -124, width: 68, height: 60)
        case .hat(.halo): CGRect(x: -46, y: -152, width: 92, height: 54)
        case .hat(.headphones): CGRect(x: -72, y: -117, width: 144, height: 90)
        case .eyewear(.monocle): CGRect(x: 0, y: -22, width: 50, height: 58)
        case .eyewear: CGRect(x: -52, y: -24, width: 104, height: 48)
        case .neckwear(.bowtie): CGRect(x: -30, y: -36, width: 60, height: 38)
        case .neckwear(.scarf): CGRect(x: -50, y: -46, width: 100, height: 66)
        case .neckwear: CGRect(x: -48, y: -42, width: 96, height: 52)
        }
    }
}
