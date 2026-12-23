import DuelCore
import SwiftUI

/// An sRGB triple that can be mixed, unlike `Color`.
struct Tone: Hashable, Sendable {
    var red, green, blue: Double

    init(_ red: Double, _ green: Double, _ blue: Double) {
        (self.red, self.green, self.blue) = (red, green, blue)
    }

    var color: Color { Color(red: red, green: green, blue: blue) }
    func opacity(_ value: Double) -> Color { color.opacity(value) }

    func mixed(with other: Tone, _ amount: Double) -> Tone {
        Tone(
            red + (other.red - red) * amount,
            green + (other.green - green) * amount,
            blue + (other.blue - blue) * amount
        )
    }

    static let white = Tone(1, 1, 1)
}

/// Everything needed to paint one flavour of jelly. `light` and `deep` shift hue instead of
/// adding white or black, which is what keeps the goo juicy rather than grey.
struct SlimeTones: Sendable {
    let base, light, deep, ink: Tone
    let bodyGradient: Gradient
    let gooGradient: Gradient

    init(base: Tone, light: Tone, deep: Tone, ink: Tone) {
        (self.base, self.light, self.deep) = (base, light, deep)
        self.ink = ink
        bodyGradient = Gradient(colors: [base.mixed(with: light, 0.3).color, base.color, base.mixed(with: deep, 0.22).color])
        gooGradient = Gradient(colors: [base.mixed(with: light, 0.2).color, base.color, base.mixed(with: deep, 0.3).color])
    }
}

extension SlimeColor {
    /// The slime's main colour. The UI borrows it for health bars and small accents.
    public var base: Color { tones.base.color }
    /// Deeper sibling of `base`, for text or strokes on white.
    public var deep: Color { tones.deep.color }
    /// Paler sibling of `base`, for soft backgrounds.
    public var light: Color { tones.light.color }

    var tones: SlimeTones {
        switch self {
        case .grape: Self.grapeTones
        case .bubblegum: Self.bubblegumTones
        case .cherry: Self.cherryTones
        case .tangerine: Self.tangerineTones
        case .lemon: Self.lemonTones
        case .lime: Self.limeTones
        case .mint: Self.mintTones
        case .sky: Self.skyTones
        }
    }

    private static let grapeTones = SlimeTones(
        base: Tone(0.66, 0.42, 0.98), light: Tone(0.85, 0.71, 1.00), deep: Tone(0.46, 0.20, 0.92),
        ink: Tone(0.17, 0.06, 0.38))
    private static let bubblegumTones = SlimeTones(
        base: Tone(1.00, 0.46, 0.75), light: Tone(1.00, 0.77, 0.89), deep: Tone(0.94, 0.20, 0.63),
        ink: Tone(0.38, 0.03, 0.24))
    private static let cherryTones = SlimeTones(
        base: Tone(1.00, 0.32, 0.38), light: Tone(1.00, 0.64, 0.61), deep: Tone(0.88, 0.07, 0.34),
        ink: Tone(0.36, 0.01, 0.11))
    private static let tangerineTones = SlimeTones(
        base: Tone(1.00, 0.56, 0.18), light: Tone(1.00, 0.80, 0.46), deep: Tone(0.98, 0.34, 0.10),
        ink: Tone(0.38, 0.09, 0.02))
    private static let lemonTones = SlimeTones(
        base: Tone(1.00, 0.82, 0.15), light: Tone(1.00, 0.95, 0.55), deep: Tone(1.00, 0.61, 0.05),
        ink: Tone(0.38, 0.18, 0.02))
    private static let limeTones = SlimeTones(
        base: Tone(0.53, 0.85, 0.22), light: Tone(0.81, 0.97, 0.50), deep: Tone(0.18, 0.71, 0.25),
        ink: Tone(0.04, 0.24, 0.09))
    private static let mintTones = SlimeTones(
        base: Tone(0.16, 0.84, 0.68), light: Tone(0.61, 0.98, 0.86), deep: Tone(0.00, 0.64, 0.68),
        ink: Tone(0.00, 0.22, 0.27))
    private static let skyTones = SlimeTones(
        base: Tone(0.24, 0.66, 1.00), light: Tone(0.63, 0.89, 1.00), deep: Tone(0.16, 0.40, 0.97),
        ink: Tone(0.03, 0.11, 0.40))
}
