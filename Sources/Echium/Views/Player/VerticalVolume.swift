import AppKit
import SwiftUI

/// The volume as a slider that stands, loud at the top: the floating bar's, over its speaker. AppKit's own, as
/// SwiftUI has none that stands on macOS 15.
struct VerticalVolume: View {
    @Environment(Player.self) private var player

    var body: some View {
        VStack(spacing: 8) {
            Image(systemName: "speaker.wave.3.fill").accessibilityHidden(true)
            Slider(volume: player.volume) { player.volume = $0 }
                .frame(width: 24, height: 120)
            Image(systemName: "speaker.fill").accessibilityHidden(true)
        }
        .font(.caption)
        .foregroundStyle(.secondary)
        .padding(.vertical, 12)
        .padding(.horizontal, 8)
    }

    private struct Slider: NSViewRepresentable {
        let volume: Float
        let set: (Float) -> Void

        func makeCoordinator() -> Coordinator { Coordinator() }

        func makeNSView(context: Context) -> NSSlider {
            let slider = NSSlider(value: Double(volume), minValue: 0, maxValue: 1, target: context.coordinator,
                                  action: #selector(Coordinator.moved))
            slider.isVertical = true
            slider.setAccessibilityLabel(String(localized: "Volume"))
            return slider
        }

        func updateNSView(_ slider: NSSlider, context: Context) {
            context.coordinator.set = set
            if slider.floatValue != volume { slider.floatValue = volume }
        }
    }

    @MainActor final class Coordinator: NSObject {
        var set: (Float) -> Void = { _ in }

        @objc func moved(_ slider: NSSlider) { set(slider.floatValue) }
    }
}
