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

/// Everything needed to paint one flavour of jelly. `deep` and `glow` shift hue instead of
/// adding black or white, which is what keeps the goo juicy rather than grey.
struct SlimeTones: Sendable {
    let base, light, deep, glow, ink, cheek: Tone
    let bodyGradient: Gradient
    let gooGradient: Gradient

    init(base: Tone, light: Tone, deep: Tone, glow: Tone, ink: Tone, cheek: Tone) {
        (self.base, self.light, self.deep) = (base, light, deep)
        (self.glow, self.ink, self.cheek) = (glow, ink, cheek)
        bodyGradient = Gradient(stops: [
            .init(color: light.color, location: 0),
            .init(color: light.mixed(with: base, 0.72).color, location: 0.3),
            .init(color: base.color, location: 0.55),
            .init(color: base.mixed(with: deep, 0.8).color, location: 0.88),
            .init(color: deep.color, location: 1),
        ])
        gooGradient = Gradient(colors: [light.mixed(with: base, 0.5).color, base.color, base.mixed(with: deep, 0.7).color])
    }
}

extension SlimeColor {
    /// The slime's main colour. The UI borrows it for health bars and small accents.
    public var base: Color { tones.base.color }
    /// Deeper sibling of `base`, for text or strokes on white.
    public var deep: Color { tones.deep.color }
    /// Paler sibling of `base`, for soft backgrounds.
    public var light: Color { tones.light.color }
    /// The blush on the slime's face.
    public var cheek: Color { tones.cheek.color }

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
        glow: Tone(1.00, 0.62, 0.98), ink: Tone(0.17, 0.06, 0.38), cheek: Tone(1.00, 0.45, 0.80))
    private static let bubblegumTones = SlimeTones(
        base: Tone(1.00, 0.46, 0.75), light: Tone(1.00, 0.77, 0.89), deep: Tone(0.94, 0.20, 0.63),
        glow: Tone(1.00, 0.76, 0.70), ink: Tone(0.38, 0.03, 0.24), cheek: Tone(1.00, 0.24, 0.48))
    private static let cherryTones = SlimeTones(
        base: Tone(1.00, 0.32, 0.38), light: Tone(1.00, 0.64, 0.61), deep: Tone(0.88, 0.07, 0.34),
        glow: Tone(1.00, 0.64, 0.42), ink: Tone(0.36, 0.01, 0.11), cheek: Tone(0.90, 0.05, 0.30))
    private static let tangerineTones = SlimeTones(
        base: Tone(1.00, 0.56, 0.18), light: Tone(1.00, 0.80, 0.46), deep: Tone(0.98, 0.34, 0.10),
        glow: Tone(1.00, 0.86, 0.36), ink: Tone(0.38, 0.09, 0.02), cheek: Tone(1.00, 0.27, 0.27))
    private static let lemonTones = SlimeTones(
        base: Tone(1.00, 0.82, 0.15), light: Tone(1.00, 0.95, 0.55), deep: Tone(1.00, 0.61, 0.05),
        glow: Tone(1.00, 0.97, 0.50), ink: Tone(0.38, 0.18, 0.02), cheek: Tone(1.00, 0.47, 0.30))
    private static let limeTones = SlimeTones(
        base: Tone(0.53, 0.85, 0.22), light: Tone(0.81, 0.97, 0.50), deep: Tone(0.18, 0.71, 0.25),
        glow: Tone(0.94, 1.00, 0.44), ink: Tone(0.04, 0.24, 0.09), cheek: Tone(1.00, 0.52, 0.50))
    private static let mintTones = SlimeTones(
        base: Tone(0.16, 0.84, 0.68), light: Tone(0.61, 0.98, 0.86), deep: Tone(0.00, 0.64, 0.68),
        glow: Tone(0.66, 1.00, 0.78), ink: Tone(0.00, 0.22, 0.27), cheek: Tone(1.00, 0.48, 0.60))
    private static let skyTones = SlimeTones(
        base: Tone(0.24, 0.66, 1.00), light: Tone(0.63, 0.89, 1.00), deep: Tone(0.16, 0.40, 0.97),
        glow: Tone(0.52, 0.96, 1.00), ink: Tone(0.03, 0.11, 0.40), cheek: Tone(1.00, 0.52, 0.78))
}
