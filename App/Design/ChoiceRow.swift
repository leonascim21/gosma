import SwiftUI

/// Picks one of a few numbers.
struct ChoiceRow: View {
    let title: String
    let choices: [Int]
    @Binding var selection: Int
    var spoken: (Int) -> String = { "\($0)" }
    @Environment(Feedback.self) private var feedback

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(title)
                .font(.label)
                .foregroundStyle(.ink)
                .accessibilityAddTraits(.isHeader)
            HStack(spacing: 8) {
                ForEach(choices, id: \.self) { choice in
                    let isSelected = choice == selection
                    Button {
                        withAnimation(.settle) { selection = choice }
                    } label: {
                        ChoicePill(text: "\(choice)", isSelected: isSelected)
                    }
                    .buttonStyle(.pressable)
                    .accessibilityLabel(spoken(choice))
                    .accessibilityAddTraits(isSelected ? .isSelected : [])
                }
            }
        }
        .sensoryFeedback(.selection, trigger: selection) { _, _ in feedback.areHapticsOn }
    }
}

/// One option in a row of equals.
struct ChoicePill: View {
    let text: String
    let isSelected: Bool

    var body: some View {
        Text(text)
            .font(.label)
            .lineLimit(1)
            .minimumScaleFactor(0.5)
            .foregroundStyle(isSelected ? .white : .ink)
            .padding(.horizontal, 8)
            .frame(maxWidth: .infinity, minHeight: 48)
            .background(isSelected ? .ink : .fog, in: .capsule)
    }
}
