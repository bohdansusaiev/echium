import SwiftUI
import YTMKit

/// The player's ⋯: what's wanted now and then, by name. In the accent while something folded into it is on.
struct PlayerMoreMenu: View {
    /// Shuffle, Repeat and Lyrics are in here too: a narrow toolbar or floating bar.
    var folded = false
    /// Save to Playlist… is in here too, for this song: a narrow floating bar.
    var saves: QueueItem?
    /// Up Next, AirPlay and Lyrics are in here too: the sidebar's card.
    var upNext: Binding<Bool>?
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
                if let song = player.current, account.isSignedIn, !player.isOnEpisode {
                    DislikeButton(videoID: song.videoID)
                    Divider()
                }
                if let upNext {
                    Toggle("Up Next", systemImage: "list.bullet", isOn: upNext)
                    Button("AirPlay…", systemImage: "airplay.audio", action: airPlay.open)
                    LyricsButton()
                    Divider()
                }
                if let saves, account.isSignedIn {
                    Button("Save to Playlist…", systemImage: "text.badge.plus") { saving = saves }
                }
                if player.isOnEpisode {   // the buttons beside Play move within it
                    Button("Previous", systemImage: "backward.fill", action: player.previous)
                    Button("Next", systemImage: "forward.fill", action: player.next)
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
        .background { if upNext != nil { AirPlayAnchor(airPlay: airPlay).accessibilityHidden(true) } }
        .help(summary)
        .modifier(SavePopover(song: saves, arrowEdge: .top, answersShortcut: answersShortcut, saving: $saving))
    }

    private var summary: LocalizedStringKey {
        if upNext != nil { return "Up Next, AirPlay, Lyrics and more" }
        return folded ? "Shuffle, Repeat, Lyrics and more" : "Mini Player, Playback Speed, Sleep Timer"
    }
}

/// Dislike, for a menu: the song playing is skipped at once, as YouTube Music does.
private struct DislikeButton: View {
    let videoID: String
    @Environment(Player.self) private var player
    @Environment(Account.self) private var account

    var body: some View {
        if account.dislikedIDs.contains(videoID) {
            Button("Remove Dislike", systemImage: "hand.thumbsdown.slash") { rate(.indifferent) }
        } else {
            Button("Dislike", systemImage: "hand.thumbsdown") {
                if player.current?.videoID == videoID { player.next() }
                rate(.dislike)
            }
        }
    }

    private func rate(_ rating: Rating) { Task { await account.rate(videoID, rating) } }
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
