import SwiftUI

/// Settings › Playback: what plays once the queue runs out and how loud, the crossfade, lyrics and downloads.
struct PlaybackPane: View {
    @Environment(Player.self) private var player

    var body: some View {
        @Bindable var player = player
        Form {
            Section("Listening") {
                Toggle(isOn: $player.autoplay) {
                    Text("Keep playing similar songs")
                    Text("When your queue ends, Fonola adds songs like the last one.")
                }
                Toggle(isOn: $player.sound.matchesLoudness) {
                    Text("Even out the volume")
                    Text("Songs play at about the same loudness, so you don’t have to adjust it.")
                }
            }
            crossfade
            LyricsSettingsSection()
            DownloadsSettingsSection()
        }
        .formStyle(.grouped)
    }

    @ViewBuilder private var crossfade: some View {
        @Bindable var player = player
        Section("Crossfade") {
            Toggle(isOn: $player.settings.enabled) {
                Text("Crossfade between songs")
                Text("The next song fades in as this one fades out.")
            }
            if player.settings.enabled { fade }
        }
        if player.settings.enabled {
            Section("Exceptions") {
                Toggle(isOn: $player.settings.gaplessAlbums) {
                    Text("Albums in order play gapless")
                    Text("No crossfade between consecutive tracks of an album.")
                }
                Toggle(isOn: $player.settings.quickFadeOnSkip) {
                    Text("Quick fade when you skip")
                    Text("Next and Previous fade over 0.8 s instead of cutting.")
                }
            }
        }
    }

    /// How it fades: only while it's on.
    @ViewBuilder private var fade: some View {
        @Bindable var player = player
        LabeledContent("Length") {
            HStack {
                Slider(value: $player.settings.length, in: 1...12, step: 1) { Text("Length") }
                    .labelsHidden()
                    .accessibilityValue("\(Int(player.settings.length)) seconds")
                Text("\(Int(player.settings.length)) s")
                    .monospacedDigit()
                    .frame(width: 34, alignment: .trailing)
            }
            .frame(width: 240)
        }
        Picker(selection: $player.settings.start) {
            ForEach(FadeStart.allCases, id: \.self) { Text($0.title).tag($0) }
        } label: {
            Text("Start the fade")
            Text("Smart times it to the end of the music, so silent outros never leave dead air.")
        }
        .tint(.primary)
        CrossfadePreview(settings: player.settings, outgoing: player.current, incoming: player.upNext)
        // By hand, not LabeledContent: its label with this caption is too wide, and the tiles drop below it.
        HStack(alignment: .top, spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text("Curve")
                Text(player.settings.curve.summary)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            HStack(spacing: 10) {
                ForEach(FadeCurve.allCases, id: \.self) { option in
                    CurveTile(curve: option, isSelected: player.settings.curve == option) {
                        player.settings.curve = option
                    }
                }
            }
            // To VoiceOver, one choice of three, as the pop-up it replaced was.
            .accessibilityRepresentation {
                Picker("Curve", selection: $player.settings.curve) {
                    ForEach(FadeCurve.allCases, id: \.self) { Text($0.title).tag($0) }
                }
                .pickerStyle(.radioGroup)
            }
        }
    }
}
