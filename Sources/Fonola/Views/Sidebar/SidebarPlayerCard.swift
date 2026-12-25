import SwiftUI

/// Style C, as drawn: a card docked at the bottom of the sidebar, the floating bar's little sister. The song has the
/// whole width, then the progress line between its times, Shuffle to Repeat, and Lyrics, Up Next, Like, Dislike, the
/// volume and ⋯. It fills with the cover's colors as the song goes on.
struct SidebarPlayerCard: View {
    let cover: Namespace.ID
    @Binding var showsUpNext: Bool
    @Environment(Player.self) private var player
    @Environment(\.showsNowPlaying) private var showsNowPlaying
    @State private var scrub = BarScrub()

    var body: some View {
        VStack(spacing: 4) {
            HStack(spacing: 9) {
                Button(action: openNowPlaying) {
                    FlyingCover(cover: cover, cornerRadius: 4)
                }
                .frame(width: 44, height: 44)
                .buttonStyle(.plain)
                .pointingHand()
                .accessibilityLabel("Open Now Playing")
                PlayingSongButton(spacing: 1, fills: true, onColor: true)
                    .help(songHelp)   // a long title is cut short here
            }
            BarTimeline(scrub: scrub).frame(height: 16)
            HStack(spacing: 0) {
                TransportButtons().frame(maxWidth: .infinity)
            }
            HStack(spacing: 0) { extras.frame(maxWidth: .infinity) }
        }
        .font(.system(size: 15))
        .buttonStyle(GlyphButtonStyle(size: 32))
        .toggleStyle(GlyphToggleStyle())
        .labelStyle(.iconOnly)
        .padding(.horizontal, 8)
        .padding(.top, 10)
        .padding(.bottom, 6)
        .background { BarFill(scrub: scrub).clipShape(.rect(cornerRadius: 16)) }
        .coordinateSpace(.named(BarScrub.space))
        .modifier(PlayerSurface(cornerRadius: 16))
        .contextMenu { PlayingSongMenu() }
        .padding(.top, 8)
    }

    @ViewBuilder private var extras: some View {
        if player.isOnEpisode { SpeedButton() } else { LyricsButton() }
        UpNextToggle(showsUpNext: $showsUpNext)
        if !player.isOnEpisode {
            LikeButton(videoID: player.current?.videoID, onColor: true)
            DislikeToggle(videoID: player.current?.videoID)
        }
        VolumeButton()
        PlayerMoreMenu(saves: player.current, answersShortcut: showsNowPlaying?.wrappedValue != true)
    }

    private var songHelp: String {
        if let problem = player.lastError { return problem }
        return player.current.map { [$0.title, $0.artist].filter { !$0.isEmpty }.joined(separator: " — ") } ?? ""
    }

    private func openNowPlaying() { showsNowPlaying?.wrappedValue = true }
}
