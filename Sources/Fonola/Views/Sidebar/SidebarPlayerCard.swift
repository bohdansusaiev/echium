import SwiftUI

/// Style C, as drawn: a card docked near the bottom of the sidebar, the floating bar's little sister. The song has
/// the whole width, then the progress line between its times, and Shuffle to Repeat with the volume. Detailed, by a
/// switch in Settings, it has a row more: Lyrics, Up Next, Like, Dislike, the volume and ⋯; else those but ⋯ are in
/// its context menu. It fills with the cover's colors as the song goes on.
struct SidebarPlayerCard: View {
    static let detailedKey = "sidebarPlayerDetailed"

    let cover: Namespace.ID
    @Binding var showsUpNext: Bool
    @Environment(Player.self) private var player
    @Environment(\.showsNowPlaying) private var showsNowPlaying
    @AppStorage(Self.detailedKey) private var isDetailed = false
    @State private var scrub = BarScrub()
    @State private var saving: QueueItem?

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
                Group {
                    TransportButtons()
                    if !isDetailed { VolumeButton() }
                }
                .frame(maxWidth: .infinity)
            }
            if isDetailed { HStack(spacing: 0) { extras.frame(maxWidth: .infinity) } }
        }
        .font(.system(size: 16))
        .buttonStyle(GlyphButtonStyle(size: 34))
        .toggleStyle(GlyphToggleStyle())
        .labelStyle(.iconOnly)
        .padding(.horizontal, 8)
        .padding(.top, 10)
        .padding(.bottom, 6)
        .background { BarFill(scrub: scrub).clipShape(.rect(cornerRadius: 16)) }
        .coordinateSpace(.named(BarScrub.space))
        .modifier(PlayerSurface(cornerRadius: 16))
        .modifier(SavePopover(song: player.current, arrowEdge: .top,
                              answersShortcut: !isDetailed && answersShortcut, saving: $saving))
        // Up Next's shortcut, the button itself being in the menu.
        .background { if !isDetailed { UpNextToggle(showsUpNext: $showsUpNext).opacity(0).accessibilityHidden(true) } }
        .contextMenu {
            if !isDetailed {
                Group {
                    if !player.isOnEpisode { LyricsButton() }
                    Toggle("Up Next", systemImage: "list.bullet", isOn: $showsUpNext)
                    if player.isOnEpisode { SpeedPicker(player: player) }
                }
                .labelStyle(.titleAndIcon)
                .toggleStyle(.automatic)
                Divider()
            }
            PlayingSongMenu()
        }
    }

    private var answersShortcut: Bool { showsNowPlaying?.wrappedValue != true }

    @ViewBuilder private var extras: some View {
        if player.isOnEpisode { SpeedButton() } else { LyricsButton() }
        UpNextToggle(showsUpNext: $showsUpNext)
        if !player.isOnEpisode {
            LikeButton(videoID: player.current?.videoID, onColor: true)
            DislikeToggle(videoID: player.current?.videoID)
        }
        VolumeButton()
        PlayerMoreMenu(saves: player.current, answersShortcut: answersShortcut)
    }

    private var songHelp: String {
        if let problem = player.lastError { return problem }
        return player.current.map { [$0.title, $0.artist].filter { !$0.isEmpty }.joined(separator: " — ") } ?? ""
    }

    private func openNowPlaying() { showsNowPlaying?.wrappedValue = true }
}
