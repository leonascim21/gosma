import SwiftUI

/// The button to use everywhere: it answers with a small sound and tap. They are part of the action, and not of a
/// style, because a style only hears of fingers: VoiceOver runs the action without a press.
///
/// In menus and dialogs, which the system draws, plain buttons play their effect themselves.
struct TapButton<Label: View>: View {
    /// Nil when what the button does already has a sound.
    var effect: Effect? = .click
    let action: () -> Void
    @ViewBuilder let label: Label
    @Environment(Feedback.self) private var feedback

    var body: some View {
        Button {
            if let effect { feedback.play(effect) }
            action()
        } label: {
            label
        }
    }
}

extension TapButton where Label == Text {
    init(_ title: String, effect: Effect? = .click, action: @escaping () -> Void) {
        self.init(effect: effect, action: action) { Text(title) }
    }
}

extension TapButton where Label == SwiftUI.Label<Text, Image> {
    init(_ title: String, systemImage: String, effect: Effect? = .click, action: @escaping () -> Void) {
        self.init(effect: effect, action: action) { SwiftUI.Label(title, systemImage: systemImage) }
    }
}

// MARK: - Styles

/// What every style does while the finger is down. The hardware gets a head start on the sound that comes when it lifts.
private struct Press: ViewModifier {
    let isPressed: Bool
    @Environment(Feedback.self) private var feedback

    func body(content: Content) -> some View {
        content
            .animation(.press, value: isPressed)
            .onChange(of: isPressed) { if isPressed { feedback.prepare() } }
    }
}

/// Shrinks the moment the finger lands.
struct PressableStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .contentShape(.rect)
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .modifier(Press(isPressed: configuration.isPressed))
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
            .modifier(Press(isPressed: configuration.isPressed))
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
            .modifier(Press(isPressed: isPressed))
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
