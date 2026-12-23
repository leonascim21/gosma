import SwiftUI

/// A screen's content with its actions pinned to the bottom. Content that fits fills the height.
/// With accessibility text sizes the actions would cover the content, so they follow it instead.
struct ActionScreen<Content: View, Actions: View>: View {
    @ViewBuilder let content: Content
    @ViewBuilder let actions: Actions
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        if typeSize.isAccessibilitySize {
            scroll {
                VStack(spacing: 24) {
                    content
                    ActionStack { actions }
                }
            }
        } else {
            scroll { content }.safeAreaBar(edge: .bottom) { ActionStack { actions } }
        }
    }

    private func scroll(@ViewBuilder _ body: @escaping () -> some View) -> some View {
        GeometryReader { screen in
            ScrollView {
                body().frame(maxWidth: .infinity, minHeight: screen.size.height, alignment: .top)
            }
            .scrollBounceBehavior(.basedOnSize)
        }
    }
}

struct ActionStack<Content: View>: View {
    @ViewBuilder let content: Content

    var body: some View {
        VStack(spacing: 8) { content }
            .padding(.horizontal, Space.margin)
            .padding(.top, 12)
            .padding(.bottom, 8)
    }
}

/// A problem, said quietly, with a way forward next to it.
struct Notice<Action: View>: View {
    let text: String
    var font: Font = .note
    /// False for what isn't a problem: VoiceOver gets to it by itself, without being interrupted.
    var announces = true
    @ViewBuilder var action: Action

    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 12) {
                message.lineLimit(1)
                Spacer(minLength: 0)
                link
            }
            VStack(alignment: .leading, spacing: 0) {
                message.fixedSize(horizontal: false, vertical: true)
                link
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .contain)
        .onChange(of: text, initial: true) { _, new in
            if announces { AccessibilityNotification.Announcement(new).post() }
        }
    }

    private var message: some View {
        Text(text).font(font).foregroundStyle(.ink)
    }

    private var link: some View {
        action
            .font(.system(.subheadline, design: .rounded, weight: .bold))
            .foregroundStyle(.ink)
            .buttonStyle(.pressable)
    }
}

extension Notice where Action == EmptyView {
    init(text: String) { self.init(text: text) { EmptyView() } }
}

struct TextLink: View {
    let title: String
    let effect: Effect
    let action: () -> Void

    init(_ title: String, effect: Effect = .click, action: @escaping () -> Void) {
        self.title = title
        self.effect = effect
        self.action = action
    }

    var body: some View {
        TapButton(effect: effect, action: action) {
            Text(title).underline().frame(minHeight: 44)
        }
    }
}
