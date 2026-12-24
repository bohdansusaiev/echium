import SwiftUI

/// Style C: a card docked at the bottom of the sidebar, small enough to leave the playlists their room. The song with
/// Save to Playlist and Like, the progress line between its times, Shuffle to Repeat, and the volume; the rest is in ⋯,
/// by name, Up Next and AirPlay too.
struct SidebarPlayerCard: View {
    let cover: Namespace.ID
    @Binding var showsUpNext: Bool
    @Environment(Player.self) private var player
    @Environment(\.showsNowPlaying) private var showsNowPlaying

    var body: some View {
        VStack(spacing: 4) {
            HStack(spacing: 8) {
                Button(action: openNowPlaying) {
                    FlyingCover(cover: cover, cornerRadius: 7)
                }
                .frame(width: 38, height: 38)
                .buttonStyle(.plain)
                .pointingHand()
                .accessibilityLabel("Open Now Playing")
                VStack(alignment: .leading, spacing: 1) {
                    Text(player.current?.title ?? "Nothing playing")
                        .font(.body.weight(.semibold))
                    Text(player.lastError ?? player.current?.artist ?? "")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                .lineLimit(1)
                .frame(maxWidth: .infinity, alignment: .leading)
                .help(songHelp)   // a long title is cut short here
                HStack(spacing: 0) {
                    if player.isOnEpisode {
                        SpeedButton(size: 11)
                    } else {
                        SaveToPlaylistButton(song: player.current, arrowEdge: .top,
                                             answersShortcut: showsNowPlaying?.wrappedValue != true)
                        LikeButton(videoID: player.current?.videoID)
                    }
                    PlayerMoreMenu(upNext: $showsUpNext)
                }
                .buttonStyle(GlyphButtonStyle(size: 26))
            }
            PlaybackTimeline(thickness: 3)
            HStack(spacing: 0) {
                TransportButtons(prominentPlay: true, playSize: 32).frame(maxWidth: .infinity)
            }
            InlineVolume(width: nil)
                .padding(.horizontal, 6)
                .frame(height: 24)
        }
        .buttonStyle(GlyphButtonStyle(size: 28))
        .toggleStyle(GlyphToggleStyle())
        .labelStyle(.iconOnly)
        .padding(10)
        .background {   // ⌥⌘U: a menu's own shortcuts work only while it's open
            UpNextToggle(showsUpNext: $showsUpNext).opacity(0).allowsHitTesting(false).accessibilityHidden(true)
        }
        .modifier(PlayerSurface(cornerRadius: 16))
        .contextMenu { PlayingSongMenu() }
        .padding(.top, 8)
    }

    private var songHelp: String {
        player.current.map { [$0.title, $0.artist].filter { !$0.isEmpty }.joined(separator: " — ") } ?? ""
    }

    private func openNowPlaying() { showsNowPlaying?.wrappedValue = true }
}
