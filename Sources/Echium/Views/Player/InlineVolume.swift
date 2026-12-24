import SwiftUI

/// A speaker filling with the volume, and its slider: short in the floating bar, as wide as there's room in the
/// sidebar's card.
struct InlineVolume: View {
    var width: CGFloat? = 84
    @Environment(Player.self) private var player

    var body: some View {
        @Bindable var player = player
        HStack(spacing: 6) {
            Image(systemName: "speaker.wave.3.fill", variableValue: Double(player.volume))
                .foregroundStyle(.secondary)
                .accessibilityHidden(true)
            Slider(value: $player.volume, in: 0...1) { Text("Volume") }
                .labelsHidden()
                .controlSize(.mini)
                .frame(width: width)
        }
    }
}
