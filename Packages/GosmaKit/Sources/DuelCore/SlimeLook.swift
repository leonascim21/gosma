import Foundation

public enum SlimeColor: String, Codable, CaseIterable, Sendable {
    case grape, bubblegum, cherry, tangerine, lemon, lime, mint, sky
}

public enum SlimeHat: String, Codable, CaseIterable, Sendable {
    case none, sprout, crown, partyHat, beanie, wizard, bow, halo, headphones
}

public enum SlimeEyewear: String, Codable, CaseIterable, Sendable {
    case none, roundGlasses, sunglasses, heartGlasses, monocle, eyepatch
}

public enum SlimeNeckwear: String, Codable, CaseIterable, Sendable {
    case none, bowtie, scarf, medal, bell
}

/// Everything the player picks about their slime. Travels to the rival's phone.
public struct SlimeLook: Codable, Hashable, Sendable {
    public var color: SlimeColor
    public var hat: SlimeHat
    public var eyewear: SlimeEyewear
    public var neckwear: SlimeNeckwear

    public init(
        color: SlimeColor = .grape,
        hat: SlimeHat = .none,
        eyewear: SlimeEyewear = .none,
        neckwear: SlimeNeckwear = .none
    ) {
        self.color = color
        self.hat = hat
        self.eyewear = eyewear
        self.neckwear = neckwear
    }

    /// The rival may run a newer version with accessories this one doesn't know:
    /// drop the unknown item instead of failing to load the whole duel.
    public init(from decoder: any Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        func item<T: RawRepresentable>(_ key: CodingKeys, or fallback: T) -> T where T.RawValue == String {
            (try? values.decode(String.self, forKey: key)).flatMap(T.init(rawValue:)) ?? fallback
        }
        color = item(.color, or: .grape)
        hat = item(.hat, or: .none)
        eyewear = item(.eyewear, or: .none)
        neckwear = item(.neckwear, or: .none)
    }

    public static func random() -> SlimeLook {
        SlimeLook(
            color: .allCases.randomElement()!,
            hat: .allCases.randomElement()!,
            eyewear: .allCases.randomElement()!,
            neckwear: .allCases.randomElement()!
        )
    }
}
