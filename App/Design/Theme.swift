import DuelCore
import SlimeKit
import SwiftUI
import UIKit

// The chrome is monochrome on purpose: every color on screen belongs to a slime.

extension ShapeStyle where Self == Color {
    static var ink: Color { Color(red: 0.090, green: 0.086, blue: 0.110) }
    static var inkSoft: Color { Color(red: 0.40, green: 0.39, blue: 0.43) }
    static var fog: Color { Color(red: 0.955, green: 0.955, blue: 0.962) }
    static var hairline: Color { Color(red: 0.89, green: 0.89, blue: 0.90) }
}

extension SlimeColor {
    /// Dark enough to stand out on white, even for a lemon slime.
    var onWhite: Color { deep.mix(with: .ink, by: 0.4) }
}

enum Space {
    static let margin: CGFloat = 24
    static let section: CGFloat = 32
}

extension Font {
    static let display = Font.system(.largeTitle, design: .rounded, weight: .bold)
    static let heading = Font.system(.title2, design: .rounded, weight: .bold)
    static let label = Font.system(.headline, design: .rounded, weight: .semibold)
    static let copy = Font.system(.body, design: .rounded, weight: .medium)
    static let note = Font.system(.subheadline, design: .rounded, weight: .medium)
}

extension Animation {
    /// Settles without overshoot. The bouncing is left to the slimes.
    static let settle = Animation.spring(duration: 0.35, bounce: 0)
    static let press = Animation.spring(duration: 0.15, bounce: 0)
}

extension AnyTransition {
    /// One text gives way to another in the same spot: the old one leaves before the new one shows.
    static var handover: AnyTransition {
        .asymmetric(
            insertion: .opacity.animation(.easeOut(duration: 0.25).delay(0.15)),
            removal: .opacity.animation(.easeOut(duration: 0.15))
        )
    }
}

/// SwiftUI can't restyle the text UIKit draws in navigation bars.
enum SystemChrome {
    static func useRoundedType() {
        let ink = UIColor(Color.ink)
        let bar = UINavigationBar.appearance()
        bar.titleTextAttributes = [.font: rounded(.headline, .semibold), .foregroundColor: ink]
        bar.largeTitleTextAttributes = [.font: rounded(.largeTitle, .bold), .foregroundColor: ink]
    }

    private static func rounded(_ style: UIFont.TextStyle, _ weight: UIFont.Weight) -> UIFont {
        // Bars don't grow with Dynamic Type; iOS shows them enlarged on long press.
        let size = UIFontDescriptor.preferredFontDescriptor(
            withTextStyle: style, compatibleWith: UITraitCollection(preferredContentSizeCategory: .large)
        ).pointSize
        let base = UIFont.systemFont(ofSize: size, weight: weight)
        return base.fontDescriptor.withDesign(.rounded).map { UIFont(descriptor: $0, size: size) } ?? base
    }
}
