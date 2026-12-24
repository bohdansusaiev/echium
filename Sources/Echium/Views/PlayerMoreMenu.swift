import SwiftUI

/// The player's ⋯: what's wanted now and then, by name. In the accent while something folded into it is on.
struct PlayerMoreMenu: View {
    /// Shuffle, Repeat and Lyrics are in here too: a narrow toolbar, the sidebar's card.
    var folded = false
    /// Save to Playlist… is in here too, for this song: the sidebar's card.
    var saves: QueueItem?
    var answersShortcut = false
    @Environment(Player.self) private var player
    @Environment(Account.self) private var account
    @State private var saving: QueueItem?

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
            }
            .labelStyle(.titleAndIcon)
            .toggleStyle(.automatic)
        } label: {
            Label("More", systemImage: "ellipsis")
                .foregroundStyle(isOn ? AnyShapeStyle(.tint) : AnyShapeStyle(.primary))
        }
        .menuStyle(.button)
        .menuIndicator(.hidden)
        .help(folded ? "Shuffle, Repeat, Lyrics and more" : "Mini Player, Playback Speed")
        .modifier(SavePopover(song: saves, arrowEdge: .top, answersShortcut: answersShortcut, saving: $saving))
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
