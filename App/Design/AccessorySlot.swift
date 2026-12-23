import SwiftUI

/// One option in the slime editor's grid. Dressing up has a sound of its own.
struct AccessorySlot<Icon: View>: View {
    let name: String
    let isSelected: Bool
    let select: () -> Void
    @ViewBuilder let icon: Icon

    var body: some View {
        TapButton(effect: nil, action: select) {
            RoundedRectangle(cornerRadius: 18)
                .fill(.fog)
                .aspectRatio(1, contentMode: .fit)
                .overlay { icon }
                .overlay {
                    RoundedRectangle(cornerRadius: 18)
                        .strokeBorder(.ink, lineWidth: 2.5)
                        .opacity(isSelected ? 1 : 0)
                }
        }
        .buttonStyle(.pressable)
        .accessibilityLabel(name)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}
