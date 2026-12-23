import DuelCore
import SlimeKit
import SwiftUI

/// Where a slime is born, and where it changes clothes later.
struct SlimeEditorView: View {
    let title: String
    let actionTitle: String
    let onSave: (String, SlimeLook) -> Void

    private let isFirstSlime: Bool
    @State private var name: String
    @State private var look: SlimeLook
    @State private var category = Category.color
    @FocusState private var isNaming: Bool
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(Feedback.self) private var feedback

    enum Category: String, CaseIterable, Identifiable {
        case color = "Color", hat = "Head", eyewear = "Face", neckwear = "Neck"
        var id: Self { self }
    }

    init(title: String, actionTitle: String, profile: Profile?, onSave: @escaping (String, SlimeLook) -> Void) {
        self.title = title
        self.actionTitle = actionTitle
        self.onSave = onSave
        isFirstSlime = profile == nil
        _name = State(initialValue: profile?.name ?? "")
        _look = State(initialValue: profile?.look ?? SlimeLook())
    }

    var body: some View {
        Group {
            if typeSize.isAccessibilitySize {
                ScrollView { VStack(spacing: 16) { identity; categories; items } }
            } else {
                VStack(spacing: 16) {
                    identity
                    categories
                    ScrollView { items }.scrollBounceBehavior(.basedOnSize)
                }
                // Overflows downwards when the keyboard is up, so the slime holds still.
                .frame(minHeight: 0, maxHeight: .infinity, alignment: .top)
            }
        }
        .scrollDismissesKeyboard(typeSize.isAccessibilitySize ? .interactively : .immediately)
        .background(.white)
        .navigationTitle(isFirstSlime ? "" : title)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            // Where the home screen, which comes next, has it too.
            if isFirstSlime {
                ToolbarItem(placement: .topBarLeading) { FeedbackMenu() }
            }
            ToolbarItem(placement: .topBarTrailing) {
                TapButton("Shuffle", systemImage: "shuffle", effect: .shuffle) { look = shuffled() }
            }
        }
        .safeAreaBar(edge: .bottom) {
            ActionStack {
                TapButton(actionTitle) {
                    if cleanName.isEmpty { isNaming = true } else { onSave(cleanName, look) }
                }
                .buttonStyle(.primary)
            }
            .dynamicTypeSize(...DynamicTypeSize.accessibility1)
        }
        // When everything scrolls, the name has to be able to move out from under the keyboard.
        .ignoresSafeArea(typeSize.isAccessibilitySize ? [] : .keyboard)
    }

    private var cleanName: String { name.trimmingCharacters(in: .whitespacesAndNewlines) }

    private var identity: some View {
        VStack(spacing: 0) {
            if isFirstSlime {
                Text(title)
                    .font(.display)
                    .multilineTextAlignment(.center)
                    .foregroundStyle(.ink)
                    .accessibilityAddTraits(.isHeader)
            }
            SlimeView(look: look, mood: .happy)
                .squish(on: look)
                .frame(height: isFirstSlime ? 250 : 290)
            TextField("Your name", text: $name, prompt: Text("Your name").foregroundStyle(.inkSoft))
                .font(.display)
                .foregroundStyle(.ink)
                .multilineTextAlignment(.center)
                .textInputAutocapitalization(.words)
                .autocorrectionDisabled()
                .submitLabel(.done)
                .focused($isNaming)
                .onChange(of: name) { _, new in
                    if new.count > Profile.maxNameLength { name = String(new.prefix(Profile.maxNameLength)) }
                }
                .accessibilityLabel("Your name")
        }
        .padding(.horizontal, Space.margin)
    }

    private var categories: some View {
        HStack(spacing: 8) {
            ForEach(Category.allCases) { choice in
                TapButton(effect: .tick) { category = choice } label: { ChoicePill(text: choice.rawValue, isSelected: choice == category) }
                    .buttonStyle(.pressable)
                    .accessibilityAddTraits(choice == category ? .isSelected : [])
            }
        }
        .padding(.horizontal, Space.margin)
    }

    private var items: some View {
        // Two rows at most, so nothing hides behind the button.
        let columns = category == .color ? 4 : 5
        return LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 12), count: columns), spacing: 12) {
            switch category {
            case .color:
                ForEach(SlimeColor.allCases, id: \.self) { color in
                    ColorSlot(color: color, isSelected: look.color == color) { change(\.color, to: color, .dye) }
                }
            case .hat:
                ForEach(SlimeHat.allCases, id: \.self) { hat in
                    AccessorySlot(name: hat.name, isSelected: look.hat == hat) { change(\.hat, to: hat, .dress) } icon: {
                        if hat == .none { NothingIcon() } else { AccessoryIcon(hat: hat).padding(6) }
                    }
                }
            case .eyewear:
                ForEach(SlimeEyewear.allCases, id: \.self) { eyewear in
                    AccessorySlot(name: eyewear.name, isSelected: look.eyewear == eyewear) { change(\.eyewear, to: eyewear, .dress) } icon: {
                        if eyewear == .none { NothingIcon() } else { AccessoryIcon(eyewear: eyewear).padding(6) }
                    }
                }
            case .neckwear:
                ForEach(SlimeNeckwear.allCases, id: \.self) { neckwear in
                    AccessorySlot(name: neckwear.name, isSelected: look.neckwear == neckwear) { change(\.neckwear, to: neckwear, .dress) } icon: {
                        if neckwear == .none { NothingIcon() } else { AccessoryIcon(neckwear: neckwear).padding(6) }
                    }
                }
            }
        }
        .padding(.horizontal, Space.margin)
        .padding(.vertical, 4)
    }

    private func change<Item: Equatable>(_ part: WritableKeyPath<SlimeLook, Item>, to item: Item, _ effect: Effect) {
        guard look[keyPath: part] != item else { return feedback.play(.tick) }
        look[keyPath: part] = item
        feedback.play(effect)
    }

    private func shuffled() -> SlimeLook {
        var next = SlimeLook.random()
        while next.color == look.color { next = .random() }
        return next
    }
}

private struct ColorSlot: View {
    let color: SlimeColor
    let isSelected: Bool
    let select: () -> Void

    var body: some View {
        TapButton(effect: nil, action: select) {
            Circle()
                .fill(color.base)
                .padding(isSelected ? 6 : 2)
                .overlay {
                    Circle().strokeBorder(.ink, lineWidth: 2.5).opacity(isSelected ? 1 : 0)
                }
                .padding(4)
                .animation(.settle, value: isSelected)
        }
        .buttonStyle(.pressable)
        .accessibilityLabel(color.name)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

private struct NothingIcon: View {
    var body: some View {
        Image(systemName: "circle.slash")
            .font(.title2.weight(.medium))
            .foregroundStyle(.inkSoft)
    }
}

private extension View {
    /// The slime reacts to being dressed.
    func squish(on look: SlimeLook) -> some View { modifier(Squish(look: look)) }
}

private struct Squish: ViewModifier {
    let look: SlimeLook
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        let lowest = reduceMotion ? 1 : 0.88
        content.keyframeAnimator(initialValue: 1.0, trigger: look) { view, height in
            view.scaleEffect(x: 2 - height, y: height, anchor: .bottom)
        } keyframes: { _ in
            SpringKeyframe(lowest, duration: 0.11, spring: .snappy)
            SpringKeyframe(1.0, duration: 0.5, spring: .bouncy(extraBounce: 0.15))
        }
    }
}
