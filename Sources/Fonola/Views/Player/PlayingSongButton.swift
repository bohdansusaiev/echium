import SwiftUI

/// The playing song's name over its artist, or while one fades into the next both names: a click opens Now Playing, as
/// one on the cover beside it does.
struct PlayingSongButton: View {
    var titleFont = Font.body.weight(.semibold)
    var artistFont = Font.callout
    var spacing: CGFloat = 2
    /// Takes the room there is, not just the words'.
    var fills = false
    /// On the floating bar's color: the artist a little darker, to be read there too.
    var onColor = false
    @Environment(Player.self) private var player
    @Environment(\.showsNowPlaying) private var showsNowPlaying

    var body: some View {
        let (title, detail) = Self.words(for: player)
        Button(action: open) {
            VStack(alignment: .leading, spacing: spacing) {
                Text(title).font(titleFont)
                Text(detail).font(artistFont)
                    .foregroundStyle(onColor ? AnyShapeStyle(QuietOnGlass()) : AnyShapeStyle(.secondary))
            }
            .lineLimit(1)
            .frame(maxWidth: fills ? .infinity : nil, alignment: .leading)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .pointingHand()
        .accessibilityLabel(detail.isEmpty ? title : "\(title), \(detail)")
        .accessibilityHint("Opens Now Playing")
    }

    static func words(for player: Player) -> (title: String, detail: String) {
        guard let song = player.current else {
            return (String(localized: "Nothing playing"), player.lastError ?? "")
        }
        guard let fade = player.fade else { return (song.title, player.lastError ?? song.artist) }
        let isGoing = player.queue.indices.contains(fade.to) && player.index != fade.to
        let fading = fade.length < 1 ? String(localized: "Quick fade") : String(localized: "Crossfading")
        return (isGoing ? "\(song.title)  →  \(player.queue[fade.to].title)" : song.title, player.lastError ?? fading)
    }

    private func open() { showsNowPlaying?.wrappedValue = true }
}
