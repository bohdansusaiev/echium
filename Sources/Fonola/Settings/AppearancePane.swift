import SwiftUI

struct AppearancePane: View {
    @AppStorage("playerStyle") private var style = PlayerStyle.standard
    @AppStorage(SidebarPlayerCard.detailedKey) private var isDetailed = false
    @AppStorage("appearance") private var appearance = AppearanceMode.automatic
    @AppStorage("accent") private var accent = AccentChoice.standard
    @AppStorage("liquidGlass") private var liquidGlass = true
    @AppStorage("livingArtwork") private var livingArtwork = true
    /// Off once, by hand: only then is the switch still here. Reduce Transparency does the same for every app.
    @State private var offersGlass = !(UserDefaults.standard.object(forKey: "liquidGlass") as? Bool ?? true)
    @AppStorage(PlayingIcon.key) private var playingIcon = PlayingIcon.still

    var body: some View {
        Form {
            Section("Look") {
                LabeledContent {
                    HStack(spacing: 14) {
                        ForEach(PlayerStyle.allCases) { option in
                            StyleTile(style: option, isSelected: style == option) { style = option }
                        }
                    }
                    .accessibilityRepresentation {
                        Picker("Player", selection: $style) {
                            ForEach(PlayerStyle.allCases) { Text($0.title).tag($0) }
                        }
                        .pickerStyle(.radioGroup)
                    }
                } label: {
                    Text("Player position")
                    Text("Where the play buttons are in the window.")
                }
                if style == .sidebar {
                    Toggle(isOn: $isDetailed) {
                        Text("Detailed sidebar player")
                        Text("Adds a row with lyrics, Up Next, like, dislike and more. "
                             + "Without it, right-click the player for them.")
                    }
                }
                Picker("Appearance", selection: $appearance) {
                    Text("Automatic").tag(AppearanceMode.automatic)
                    Text("Light").tag(AppearanceMode.light)
                    Text("Dark").tag(AppearanceMode.dark)
                }
                .tint(.primary)
                // Here too, not only in the main window: with it closed, Settings and the mini player still follow.
                .onChange(of: appearance) { NSApp.appearance = appearance.nsAppearance }
                LabeledContent {
                    AccentSwatches(selection: $accent)
                        .onChange(of: accent) { accent.applyToAppKit() }
                } label: {
                    Text("Accent color")
                    Text("The color of buttons and switches. System uses the one from your Mac’s settings.")
                }
            }
            SidebarSettingsSection()
            Section("Motion") {
                if offersGlass { Toggle("Liquid Glass", isOn: $liquidGlass) }
                Toggle(isOn: $livingArtwork) {
                    Text("Moving background in Now Playing")
                    Text("The colors of the album cover move slowly behind the song.")
                }
                LabeledContent {
                    HStack(spacing: 14) {
                        ForEach(PlayingIcon.allCases) { option in
                            PlayingIconTile(icon: option, isSelected: playingIcon == option) { playingIcon = option }
                        }
                    }
                    .accessibilityRepresentation {
                        Picker("Dock icon while a song plays", selection: $playingIcon) {
                            ForEach(PlayingIcon.allCases) { Text($0.title).tag($0) }
                        }
                        .pickerStyle(.radioGroup)
                    }
                } label: {
                    Text("Dock icon while a song plays")
                    Text("The record stops in Low Power Mode, or if your Mac is set to reduce motion.")
                }
            }
        }
        .formStyle(.grouped)
    }
}
