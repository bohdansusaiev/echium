import SwiftUI

/// What the buttons either side of Play do: the song before and after, or 15 seconds back and 30 on in a podcast.
struct PlayerStep {
    let title: LocalizedStringKey
    let symbol: String
    let action: @MainActor () -> Void
}

extension Player {
    /// A podcast's episode is playing, or paused.
    var isOnEpisode: Bool { current?.isEpisode == true && !isLive }

    var stepBack: PlayerStep {
        isOnEpisode ? PlayerStep(title: "Back 15 Seconds", symbol: "gobackward.15") { self.skip(by: -15) }
            : PlayerStep(title: "Previous", symbol: "backward.fill", action: previous)
    }

    var stepForward: PlayerStep {
        isOnEpisode ? PlayerStep(title: "Forward 30 Seconds", symbol: "goforward.30") { self.skip(by: 30) }
            : PlayerStep(title: "Next", symbol: "forward.fill", action: next)
    }
}

/// One of the two, as an icon.
struct StepButton: View {
    let step: PlayerStep

    var body: some View {
        Button(action: step.action) { Label(step.title, systemImage: step.symbol) }
            .imageScale(step.symbol.hasPrefix("go") ? .large : .medium)   // there's a number to read in it
            .help(step.title)
    }
}

/// How fast the podcast goes, in the player while one plays.
struct SpeedButton: View {
    var size: CGFloat = 13
    @Environment(Player.self) private var player

    var body: some View {
        Menu {
            SpeedPicker(player: player).pickerStyle(.inline).labelsHidden()
        } label: {
            Text(verbatim: SpeedPicker.text(player.speed))
                .font(.system(size: size, weight: .semibold))
                .monospacedDigit()
                .foregroundStyle(player.speed == 1 ? AnyShapeStyle(.primary) : AnyShapeStyle(.tint))
                .fixedSize()
        }
        .menuStyle(.button)
        .menuIndicator(.hidden)
        .help("Playback Speed")
        .accessibilityLabel("Playback Speed")
        .accessibilityValue(SpeedPicker.text(player.speed))
    }
}
