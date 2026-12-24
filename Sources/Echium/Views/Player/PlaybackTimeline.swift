import SwiftUI

/// The progress line between the time played and the song's length, small and in tabular digits.
struct PlaybackTimeline: View {
    var thickness: CGFloat = 4

    var body: some View {
        HStack(spacing: 8) {
            TimePlayed()
            SeekBar(thickness: thickness)
            SongLength()
        }
        .font(.subheadline.monospacedDigit())
        .foregroundStyle(.secondary)
    }
}
