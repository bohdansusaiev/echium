import SwiftUI

/// The song now playing, in the toolbar, as drawn: cover, title and artist over the progress line, then Like and
/// Dislike, filling with the cover's colors as the floating bar does. Under the pointer the artist gives way to the
/// time played and the song's length. A live stream has a red dot
/// before the artist. Clicking the song opens Now Playing.
struct NowPlayingLCD: View {
    /// Where the cover flies to and from Now Playing's.
    let cover: Namespace.ID
    @Environment(Player.self) private var player
    @Environment(\.showsNowPlaying) private var showsNowPlaying
    @State private var hovering = false
    @State private var scrub = BarScrub()

    var body: some View {
        let showsTimes = player.current != nil && player.duration > 0 && !player.isLive
            && (hovering || scrub.dragTo != nil)
        let showsLive = player.isLive && player.fade == nil && player.lastError == nil
        // Here, as in the view below it takes a second to compile.
        let song: String = "\(title), \(subtitle)" + (showsLive ? ", Live" : "")
        HStack(spacing: 9) {
            Button(action: open) {
                FlyingCover(cover: cover, cornerRadius: 4)
                    .frame(width: 34, height: 34)
                    .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .pointingHand()
            .accessibilityLabel("Open Now Playing")
            VStack(spacing: 0) {
                Button(action: open) {
                    VStack(alignment: .leading, spacing: 0) {
                        Text(title).font(.headline)
                        HStack(spacing: 5) {
                            if showsLive { LiveDot() }
                            Text(subtitle)
                                .foregroundStyle(player.fade == nil ? AnyShapeStyle(QuietOnGlass())
                                                 : AnyShapeStyle(.tint))
                        }
                        .font(.callout)
                        .opacity(showsTimes ? 0 : 1)
                    }
                    .lineLimit(1)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .pointingHand()
                .accessibilityLabel(song)
                .accessibilityHint("Opens Now Playing")
                .overlay(alignment: .bottom) {
                    if showsTimes {
                        SongTimes(at: scrub.dragTo)
                            .font(.callout)
                            .foregroundStyle(QuietOnGlass())
                            .allowsHitTesting(false)
                            .accessibilityHidden(true)
                    }
                }
                ScrubLine(scrub: scrub).frame(height: 9)
            }
            if !player.isOnEpisode {
                HStack(spacing: 0) {
                    LikeButton(videoID: player.current?.videoID, onColor: true)
                    DislikeToggle(videoID: player.current?.videoID)
                }
                .labelStyle(.iconOnly)
                .buttonStyle(GlyphButtonStyle(size: 30))
            }
        }
        .padding(.leading, 5)
        .padding(.trailing, player.isOnEpisode ? 12 : 5)
        .frame(minWidth: 220, maxWidth: 420)
        .frame(height: 44)
        .background { BarFill(scrub: scrub).clipShape(.rect(cornerRadius: 14)) }
        .coordinateSpace(.named(BarScrub.space))
        .modifier(PlayerSurface(cornerRadius: 14))
        .contextMenu { PlayingSongMenu() }
        .onHover { hovering = $0 }
        .animation(.easeOut(duration: 0.15), value: showsTimes)
        .help(player.lastError ?? "")
    }

    private func open() { showsNowPlaying?.wrappedValue = true }

    private var title: String {
        guard let current = player.current else { return MainWindow.title }
        if let fade = player.fade, player.queue.indices.contains(fade.to), player.index != fade.to {
            return "\(current.title)  →  \(player.queue[fade.to].title)"
        }
        return current.title
    }

    private var subtitle: String {
        if let error = player.lastError { return error }
        if let fade = player.fade { return fade.length < 1 ? "Quick fade" : "Crossfading" }
        return player.current?.artist ?? "Nothing playing"
    }
}
