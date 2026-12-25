import SwiftUI
import YTMKit

/// The player's ⋯: what's wanted now and then, by name. In the accent while something folded into it is on.
struct PlayerMoreMenu: View {
    /// Shuffle, Repeat and Lyrics are in here too: a narrow toolbar or floating bar.
    var folded = false
    /// Save to Playlist… is for this song.
    var saves: QueueItem?
    /// The edge Save to Playlist's popover opens over.
    var savesFrom = Edge.top
    var answersShortcut = false
    @Environment(Player.self) private var player
    @Environment(Account.self) private var account
    @Environment(SleepTimer.self) private var sleepTimer: SleepTimer?
    @State private var saving: QueueItem?
    @State private var airPlay = AirPlayFromMenu()

    var body: some View {
        @Bindable var player = player
        let isOn = folded && (player.isShuffled || player.repeats != .off) || player.speed != 1 && !player.isOnEpisode
        Menu {
            Group {
                if folded {
                    Toggle("Shuffle", systemImage: "shuffle", isOn: $player.isShuffled)
                    RepeatPicker(player: player)
                    LyricsButton()
                    Divider()
                }
                Button("AirPlay…", systemImage: "airplay.audio", action: airPlay.open)
                if let saves, account.isSignedIn {
                    Button("Save to Playlist…", systemImage: "text.badge.plus") { saving = saves }
                }
                if player.isOnEpisode {   // the buttons beside Play move within it
                    Button("Previous", systemImage: "backward.fill", action: player.previous)
                    Button("Next", systemImage: "forward.fill", action: player.next)
                    Divider()
                }
                if let song = player.current {
                    Divider()
                    SongPageItems(track: Track(song))
                    Divider()
                }
                MiniPlayerButton()
                SpeedPicker(player: player)
                if let sleepTimer { SleepTimerPicker(timer: sleepTimer).pickerStyle(.menu) }
            }
            .labelStyle(.titleAndIcon)
            .toggleStyle(.automatic)
        } label: {
            Label("More", systemImage: "ellipsis")
                .foregroundStyle(isOn ? AnyShapeStyle(.tint) : AnyShapeStyle(.primary))
        }
        .menuStyle(.button)
        .menuIndicator(.hidden)
        .background { AirPlayAnchor(airPlay: airPlay).accessibilityHidden(true) }
        .help(summary)
        .modifier(SavePopover(song: saves, arrowEdge: savesFrom, answersShortcut: answersShortcut, saving: $saving))
    }

    private var summary: LocalizedStringKey {
        folded ? "Shuffle, Repeat, Lyrics and more" : "AirPlay, Save to Playlist, Mini Player and more"
    }
}

/// How fast songs play, or a podcast while one does, their pitch kept: the player's ⋯ and the Controls menu.
struct SpeedPicker: View {
    @Bindable var player: Player

    var body: some View {
        Picker("Playback Speed", systemImage: "gauge.with.dots.needle.50percent", selection: $player.speed) {
            ForEach(player.isOnEpisode ? Self.forSpeech : Self.forMusic, id: \.self) { speed in
                if speed == 1 { Text("Normal").tag(speed) } else { Text(verbatim: Self.text(speed)).tag(speed) }
            }
        }
        .pickerStyle(.menu)
    }

    static let forMusic: [Float] = [0.75, 1, 1.25, 1.5]
    static let forSpeech: [Float] = [0.75, 1, 1.2, 1.5, 1.75, 2]

    /// "1.2×"
    static func text(_ speed: Float) -> String {
        Double(speed).formatted(.number.precision(.fractionLength(0...2))) + "×"
    }
}
