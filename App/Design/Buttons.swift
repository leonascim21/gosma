import SwiftUI

/// Shrinks the moment the finger lands.
struct PressableStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .contentShape(.rect)
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .animation(.press, value: configuration.isPressed)
    }
}

/// The one thing to do on a screen.
struct PrimaryButtonStyle: ButtonStyle {
    var isBusy = false
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        CapsuleLabel(isPressed: configuration.isPressed, fill: isEnabled || isBusy ? .ink : .hairline) {
            configuration.label
                .foregroundStyle(isEnabled || isBusy ? .white : .inkSoft)
                .opacity(isBusy ? 0 : 1)
                .overlay { if isBusy { ProgressView().tint(.white) } }
        }
    }
}

struct SecondaryButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        CapsuleLabel(isPressed: configuration.isPressed, fill: .fog) {
            configuration.label.foregroundStyle(isEnabled ? .ink : .inkSoft)
        }
    }
}

/// Text only, with a full-size target.
struct QuietButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.label)
            .foregroundStyle(isEnabled ? .ink : .inkSoft)
            .multilineTextAlignment(.center)
            .frame(maxWidth: .infinity, minHeight: 48)
            .contentShape(.rect)
            .opacity(configuration.isPressed ? 0.5 : 1)
            .animation(.press, value: configuration.isPressed)
    }
}

private struct CapsuleLabel<Label: View>: View {
    let isPressed: Bool
    let fill: Color
    @ViewBuilder let label: Label

    var body: some View {
        label
            .font(.label)
            .multilineTextAlignment(.center)
            .padding(.horizontal, 20)
            .padding(.vertical, 12)
            .frame(maxWidth: .infinity, minHeight: 56)
            .background(fill, in: .capsule)
            .contentShape(.capsule)
            .scaleEffect(isPressed ? 0.97 : 1)
            .animation(.press, value: isPressed)
    }
}

extension ButtonStyle where Self == PressableStyle {
    static var pressable: Self { .init() }
}

extension ButtonStyle where Self == PrimaryButtonStyle {
    static var primary: Self { .init() }
    static func primary(isBusy: Bool) -> Self { .init(isBusy: isBusy) }
}

extension ButtonStyle where Self == SecondaryButtonStyle {
    static var secondary: Self { .init() }
}

extension ButtonStyle where Self == QuietButtonStyle {
    static var quiet: Self { .init() }
}
