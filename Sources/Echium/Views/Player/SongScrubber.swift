import SwiftUI

/// The song display's second line under the pointer (the design's option A): the line with its playhead, between the
/// time played and the song's length. The playhead and the time follow a drag; the song jumps once, when you let go.
/// A click jumps there. ScrubberMouse takes the drag, so it never moves the window instead.
struct SongScrubber: View {
    /// Whether a drag is on, so the song display keeps the scrubber when the pointer strays off it.
    @Binding var isDragging: Bool
    @Environment(Player.self) private var player
    /// Where a drag would land, in seconds; nil when none is on.
    @State private var dragTo: Double?

    var body: some View {
        let duration = player.duration
        let at = dragTo ?? min(player.position, duration)
        HStack(spacing: 6) {
            TimePlayed(at: at)
                .foregroundStyle(dragTo == nil ? HierarchicalShapeStyle.secondary : .primary)
            ScrubberLine(fraction: duration > 0 ? at / duration : 0)
                .overlay { ScrubberMouse(onChange: drag, onEnd: release) }
            SongLength().foregroundStyle(.secondary)
        }
        .font(.subheadline.monospacedDigit())
        .playbackPositionAccessibility(player)
        .onDisappear { isDragging = false }
    }

    private func drag(to fraction: Double) {
        dragTo = player.duration * fraction
        isDragging = true
    }

    private func release(at fraction: Double) {
        if player.duration > 0 { player.seek(to: player.duration * fraction) }
        dragTo = nil
        isDragging = false
    }
}
