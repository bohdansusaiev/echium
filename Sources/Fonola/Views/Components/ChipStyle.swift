import SwiftUI

/// A chip that narrows a page down (Home's moods, Search's kinds): a soft capsule, filled with the text colour while
/// it's chosen.
struct ChipStyle: ToggleStyle {
    func makeBody(configuration: Configuration) -> some View {
        Button { configuration.isOn.toggle() } label: {
            configuration.label
                .fontWeight(.medium)
                .padding(.horizontal, 13)
                .frame(height: 30)
                .foregroundStyle(configuration.isOn ? AnyShapeStyle(Color.canvas) : AnyShapeStyle(TextOnGlass()))
                .background(configuration.isOn ? AnyShapeStyle(.primary) : AnyShapeStyle(.fill.tertiary), in: .capsule)
                .contentShape(.capsule)
        }
        .buttonStyle(.plain)
        .pointingHand()
        .accessibilityAddTraits(configuration.isOn ? .isSelected : [])
    }
}
