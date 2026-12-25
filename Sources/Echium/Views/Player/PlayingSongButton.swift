import SwiftUI

/// The playing song's name over its artist: a click opens Now Playing, as one on the cover beside it does.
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
        let title = player.current?.title ?? String(localized: "Nothing playing")
        let detail = player.lastError ?? player.current?.artist ?? ""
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

    private func open() { showsNowPlaying?.wrappedValue = true }
}
