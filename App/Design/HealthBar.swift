import SwiftUI

/// Drops at once when a hit lands; the lost part lingers for a beat so the eye can measure it.
struct HealthBar: View {
    /// 0...1
    let value: Double
    let color: Color
    /// Where the bar is anchored. The two bars of an arena mirror each other.
    var edge: HorizontalAlignment = .leading

    @State private var trail: Double?

    var body: some View {
        GeometryReader { bar in
            ZStack(alignment: Alignment(horizontal: edge, vertical: .center)) {
                Capsule().fill(.fog)
                Capsule().fill(color.opacity(0.35)).frame(width: bar.size.width * (trail ?? value))
                Capsule().fill(color).frame(width: bar.size.width * value)
            }
        }
        .frame(height: 12)
        .clipShape(.capsule)
        .onChange(of: value) { old, new in
            if trail == nil { trail = old }
            withAnimation(.easeInOut(duration: 0.5).delay(0.4)) { trail = new }
        }
        .accessibilityHidden(true)
    }
}
