import DuelCore
import SlimeKit
import SwiftUI

/// Drops at once when a hit lands; the lost part lingers for a beat so the eye can measure it.
struct HealthBar: View {
    /// 0...1
    let value: Double
    let color: SlimeColor
    /// Where the bar is anchored. The two bars of an arena mirror each other.
    var edge: HorizontalAlignment = .leading

    @State private var trail: Double?
    @Environment(\.colorSchemeContrast) private var contrast

    var body: some View {
        let fill = contrast == .increased ? color.onWhite : color.base
        GeometryReader { bar in
            ZStack(alignment: Alignment(horizontal: edge, vertical: .center)) {
                Capsule().fill(.fog)
                Capsule().fill(fill.opacity(0.35)).frame(width: bar.size.width * (trail ?? value))
                Capsule().fill(fill).frame(width: bar.size.width * value)
            }
        }
        .frame(height: 12)
        .clipShape(.capsule)
        .overlay {
            if contrast == .increased { Capsule().strokeBorder(.inkSoft, lineWidth: 1) }
        }
        .onChange(of: value) { old, new in
            if trail == nil { trail = old }
            withAnimation(.easeInOut(duration: 0.5).delay(0.4)) { trail = new }
        }
        .accessibilityHidden(true)
    }
}
