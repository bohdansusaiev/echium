import SwiftUI
import YTMKit

/// Shuffle, Previous, Play/Pause, Next, Repeat; in a podcast 15 seconds back, Play/Pause and 30 on. Play is a
/// little bigger than the others. Each place sets how its toggles look.
struct TransportButtons: View {
    var playSize: CGFloat = 20
    /// Narrow toolbar: Previous, Play/Pause, Next only (Shuffle and Repeat move into More).
    var compact = false
    @Environment(Player.self) private var player

    var body: some View {
        @Bindable var player = player
        let isMusic = !player.isOnEpisode
        if !compact, isMusic {
            Toggle("Shuffle", systemImage: "shuffle", isOn: $player.isShuffled).help("Shuffle")
        }
        StepButton(step: player.stepBack)
        Button(player.isPlaying ? "Pause" : "Play",
               systemImage: player.isPlaying ? "pause.fill" : "play.fill",
               action: player.togglePlay)
            .font(.system(size: playSize))
            .contentTransition(.symbolEffect(.replace))
            .help(player.isPlaying ? "Pause (Space)" : "Play (Space)")
        StepButton(step: player.stepForward)
        if !compact, isMusic {
            RepeatButton()
        }
    }
}

/// Right-click on a player: its song's menu, but for queueing what's playing already.
struct PlayingSongMenu: View {
    @Environment(Player.self) private var player

    var body: some View {
        if let song = player.current {
            SongMenu(track: Track(song), showsPlayNext: false, showsAddToQueue: false)
        }
    }
}

/// The toolbar's group after the song: Lyrics, Up Next, Volume and ⋯, as in the floating bar.
struct PlayerExtras: View {
    @Binding var showsUpNext: Bool
    /// Narrow toolbar: Lyrics moves into More, with Shuffle and Repeat.
    var compact = false
    @Environment(Player.self) private var player
    @Environment(\.showsNowPlaying) private var showsNowPlaying

    var body: some View {
        if player.isOnEpisode { SpeedButton() } else if !compact { LyricsButton() }
        UpNextToggle(showsUpNext: $showsUpNext)
        VolumeButton()
        PlayerMoreMenu(folded: compact, saves: player.current, savesFrom: .bottom,
                       answersShortcut: showsNowPlaying?.wrappedValue != true)
    }
}

/// Opens Now Playing on its Lyrics.
struct LyricsButton: View {
    @Environment(\.showsNowPlaying) private var showsNowPlaying
    @AppStorage("nowPlayingTab") private var tab = NowPlayingTab.upNext
    @AppStorage("nowPlayingShowsPanel") private var showsPanel = true

    var body: some View {
        Button("Lyrics", systemImage: "quote.bubble", action: open).help("Lyrics")
    }

    private func open() {
        tab = .lyrics
        showsPanel = true   // collapsed by clicking its tab, it opens again
        showsNowPlaying?.wrappedValue = true
    }
}

/// Shows or hides the Up Next panel (⌥⌘U).
struct UpNextToggle: View {
    @Binding var showsUpNext: Bool

    var body: some View {
        Toggle("Up Next", systemImage: "list.bullet", isOn: $showsUpNext)
            .keyboardShortcut("u", modifiers: [.command, .option])
            .help("Up Next (⌥⌘U)")
    }
}

/// The speaker, filling with the volume; click it for the slider.
struct VolumeButton: View {
    /// The edge the slider opens over: the top in the floating bar, the bottom in the toolbar.
    var arrowEdge = Edge.bottom
    @Environment(Player.self) private var player
    @State private var showsVolume = false

    var body: some View {
        Button(action: toggle) {
            Label {
                Text("Volume")
            } icon: {
                Image(systemName: "speaker.wave.3.fill", variableValue: Double(player.volume))
            }
        }
        .help("Volume")
        .popover(isPresented: $showsVolume, arrowEdge: arrowEdge) { VerticalVolume() }
    }

    private func toggle() { showsVolume.toggle() }
}

/// Quiet to loud, with a speaker at each end.
struct VolumeSlider: View {
    @Environment(Player.self) private var player

    var body: some View {
        @Bindable var player = player
        HStack(spacing: 10) {
            Image(systemName: "speaker.fill").font(.caption).accessibilityHidden(true)
            Slider(value: $player.volume, in: 0...1) { Text("Volume") }
                .labelsHidden()
            Image(systemName: "speaker.wave.3.fill").font(.caption).accessibilityHidden(true)
        }
        .foregroundStyle(.secondary)
    }
}

/// Thumbs up: likes the song on YouTube Music, or takes the like back. Off while signed out.
struct LikeButton: View {
    let videoID: String?
    /// On the floating bar's color, where the accent would be lost: a filled thumb says it.
    var onColor = false
    @Environment(Account.self) private var account

    var body: some View {
        let liked = videoID.map(account.likedIDs.contains) ?? false
        Button(liked ? "Remove from Liked Songs" : "Like",
               systemImage: liked ? "hand.thumbsup.fill" : "hand.thumbsup") {
            guard let videoID else { return }
            Task { await account.setLiked(!liked, videoID: videoID) }
        }
        .labelStyle(.iconOnly)
        .foregroundStyle(onColor ? AnyShapeStyle(.primary) : liked ? AnyShapeStyle(.tint) : AnyShapeStyle(.secondary))
        .contentTransition(.symbolEffect(.replace))
        .disabled(videoID == nil || !account.isSignedIn)
    }
}

/// The playback position as a thin line; click or drag along it to seek, where you let go. Full, and
/// still, for a live stream.
struct SeekBar: View {
    var thickness: CGFloat = 4
    /// The strip you can click or drag in; the line is centred in it.
    var height: CGFloat?
    /// Live preview position (in seconds) during trackpad scrubbing.
    var previewPosition: Double?
    var fillColor: Color?
    var trackColor: Color?
    @Environment(Player.self) private var player

    var body: some View {
        GeometryReader { geo in
            let pos = previewPosition ?? player.position
            let fraction = player.isLive ? 1 : player.duration > 0 ? min(1, max(0, pos / player.duration)) : 0
            ZStack(alignment: .leading) {
                Capsule().fill(trackColor.map { AnyShapeStyle($0) } ?? AnyShapeStyle(.quaternary))
                Capsule().fill(fillColor.map { AnyShapeStyle($0) } ?? AnyShapeStyle(.primary))
                    .frame(width: geo.size.width * fraction)
            }
            .frame(height: thickness)
            .frame(maxHeight: .infinity)
        }
        .overlay {   // a drag on it never moves the window instead
            if !player.isLive { ScrubberMouse(onEnd: seek) }
        }
        .frame(height: height ?? thickness + 8)
        .playbackPositionAccessibility(player)
    }

    private func seek(to fraction: Double) {
        if player.duration > 0 { player.seek(to: player.duration * fraction) }
    }
}

extension View {
    /// One "Playback position" element for VoiceOver, adjustable 10 s at a time.
    func playbackPositionAccessibility(_ player: Player) -> some View {
        accessibilityElement()
            .accessibilityLabel("Playback position")
            .accessibilityValue(player.isLive ? String(localized: "Live")
                                              : "\(timeText(player.position)) of \(timeText(player.duration))")
            .accessibilityAdjustableAction { direction in
                switch direction {
                case .increment: player.seek(to: min(player.duration, player.position + 10))
                case .decrement: player.seek(to: max(0, player.position - 10))
                @unknown default: break
                }
            }
    }
}

/// "1:23" for a number of seconds, "7:15:00" past an hour (DJ sets).
func timeText(_ seconds: Double) -> String {
    guard (0..<1e15).contains(seconds) else { return "0:00" }   // not a number, or more than an Int holds
    let pattern: Duration.TimeFormatStyle.Pattern = seconds >= 3600 ? .hourMinuteSecond : .minuteSecond
    return Duration.seconds(Int(seconds)).formatted(.time(pattern: pattern))
}

/// Album art, or a neutral tile while it loads.
struct ArtworkView: View {
    let url: URL?
    /// Shown while `url` loads or if it fails: the size YouTube gave, when `url` asks for a bigger one.
    var fallback: URL?
    /// How large it's shown: no more of the picture is kept than that takes.
    var size = Covers.Size.full
    /// The same thing's cover under a new address (its page read again): the one shown stays until that has come.
    var keepsLast = false
    /// The cover shown, kept here: `Covers` may let it go. Not observed: one that was there already draws once.
    @State private var held = Held()
    /// The last cover that came after the view did.
    @State private var arrived: URL?

    @MainActor private final class Held {
        private var cover: (url: URL, image: CGImage)?

        func image(_ url: URL, _ size: Covers.Size, keepsLast: Bool) -> CGImage? {
            if cover?.url != url {
                if let image = Covers.cached(url, size) { cover = (url, image) } else if !keepsLast { cover = nil }
            }
            return cover?.image
        }

        func has(_ url: URL) -> Bool { cover?.url == url }

        func keep(_ image: CGImage, of url: URL) { cover = (url, image) }
    }

    var body: some View {
        let source = url?.unboxed
        // A cover already decoded shows at once, without a frame of placeholder; one that arrives draws this again.
        let image = source.flatMap { [arrived] in _ = arrived; return held.image($0, size, keepsLast: keepsLast) }
        Group {
            if let image {
                Image(decorative: image, scale: 1).resizable().scaledToFill()
            } else if let fallback {   // loading, or there's no bigger one: the size YouTube gave, likely cached
                ArtworkView(url: fallback, size: size)
            } else {
                Rectangle().fill(.quaternary)
            }
        }
        .task(id: source) { await load(source) }
        .accessibilityHidden(true)
    }

    private func load(_ source: URL?) async {
        guard let source, !held.has(source),
              let image = await Covers.image(for: source, size), !Task.isCancelled else { return }
        held.keep(image, of: source)
        arrived = source
    }
}
