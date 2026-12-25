import SwiftUI
import WidgetShared

/// The time played, before the line in every player; LIVE for a live stream. A view of its own, so each tick draws it
/// alone.
struct TimePlayed: View {
    /// Where a drag on the line would land, in seconds; nil while there's none.
    var at: Double?
    /// Now Playing's bigger LIVE.
    var large = false
    @Environment(Player.self) private var player

    var body: some View {
        if player.isLive {
            LiveTag(large: large)
        } else {
            // As wide as it gets, so the line beside it doesn't move as the digits change.
            Text(timeText(player.duration)).hidden()
                .overlay(alignment: .leading) { Text(timeText(at ?? player.position)).fixedSize() }
                .fixedSize()
        }
    }
}

/// The song's length, after the line; nothing for a live stream, which has none.
struct SongLength: View {
    @Environment(Player.self) private var player

    var body: some View {
        if !player.isLive { Text(timeText(player.duration)).fixedSize() }
    }
}

/// Both, one at each end, for a line that has them under it.
struct SongTimes: View {
    var at: Double?
    var large = false

    var body: some View {
        HStack {
            TimePlayed(at: at, large: large)
            Spacer()
            SongLength()
        }
        .monospacedDigit()
    }
}
