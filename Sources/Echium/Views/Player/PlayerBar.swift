import SwiftUI

/// Style B, as in the design: a floating bar along the bottom of the content. The song (with its
/// like) on the left, the transport over the progress line in the middle, Lyrics, Up Next, AirPlay
/// and the volume on the right. In a narrow window Shuffle, Repeat, Lyrics and Save to Playlist fold into ⋯, so that
/// the song's name keeps its room.
struct PlayerBar: View {
    @Binding var showsUpNext: Bool
    let cover: Namespace.ID
    @Environment(Player.self) private var player
    @Environment(\.showsNowPlaying) private var showsNowPlaying
    @State private var barWidth: CGFloat = 0
    private var isCompact: Bool { barWidth > 0 && barWidth < 800 }

    /// Scales the center progress strip proportionally with the bar's width, from 280 pt up to 800 pt.
    nonisolated static func timelineMaxWidth(for barWidth: CGFloat) -> CGFloat {
        min(800, max(280, (barWidth * 0.42).rounded()))
    }

    var body: some View {
        HStack(spacing: 16) {
            HStack(spacing: 12) {
                Button(action: openNowPlaying) {
                    FlyingCover(cover: cover, cornerRadius: 9)
                }
                .frame(width: 50, height: 50)
                .buttonStyle(.plain)
                .pointingHand()
                .accessibilityLabel("Open Now Playing")
                VStack(alignment: .leading, spacing: 2) {
                    Text(player.current?.title ?? "Nothing playing").fontWeight(.semibold)
                    Text(player.lastError ?? player.current?.artist ?? "")
                        .font(.callout)
                        .foregroundStyle(.secondary)
                }
                .lineLimit(1)
                if !isCompact {
                    SaveToPlaylistButton(song: player.current, arrowEdge: .top,
                                         answersShortcut: showsNowPlaying?.wrappedValue != true)
                }
                LikeButton(videoID: player.current?.videoID)
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            VStack(spacing: 2) {
                HStack(spacing: 8) { TransportButtons(prominentPlay: true, compact: isCompact) }
                PlaybackTimeline(thickness: 4)
            }
            .frame(minWidth: isCompact ? 180 : 280, maxWidth: isCompact ? 240 : Self.timelineMaxWidth(for: barWidth))

            if isCompact {
                HStack(spacing: 2) {
                    UpNextToggle(showsUpNext: $showsUpNext)
                    AirPlayButton()
                    VolumeButton()
                    if player.isOnEpisode { SpeedButton() }
                    PlayerMoreMenu(folded: true, saves: player.current,
                                   answersShortcut: showsNowPlaying?.wrappedValue != true)
                }
            } else {
                extras
            }
        }
        .buttonStyle(GlyphButtonStyle())
        .toggleStyle(GlyphToggleStyle())
        .labelStyle(.iconOnly)
        .padding(.horizontal, 14)
        .frame(height: 76)
        .frame(minWidth: 0, maxWidth: .infinity)   // the room there is, not what's in it
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { barWidth = $0 }
        .modifier(PlayerSurface(cornerRadius: 28))
        .contextMenu { PlayingSongMenu() }
        .padding(12)
    }

    /// With the slider while there's room for it, or the speaker and its popover.
    private var extras: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 2) {
                if player.isOnEpisode { SpeedButton() } else { LyricsButton() }
                UpNextToggle(showsUpNext: $showsUpNext)
                MiniPlayerButton()
                AirPlayButton()
                InlineVolume().padding(.horizontal, 4)
            }
            HStack(spacing: 2) {
                if player.isOnEpisode { SpeedButton() } else { LyricsButton() }
                UpNextToggle(showsUpNext: $showsUpNext)
                MiniPlayerButton()
                AirPlayButton()
                VolumeButton()
            }
        }
        .frame(maxWidth: .infinity, alignment: .trailing)
    }

    private func openNowPlaying() { showsNowPlaying?.wrappedValue = true }
}
