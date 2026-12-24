import SwiftUI
import YTMKit

/// Settings › Playback › Lyrics: how large Now Playing's lyrics show, and where they come from.
struct LyricsSettingsSection: View {
    @AppStorage("lyricsSource") private var source = LyricsPreference.automatic
    @AppStorage("lyricsTextSize") private var textSize = LyricsTextSize.medium

    var body: some View {
        Section("Lyrics") {
            Picker(selection: $textSize) {
                Text("Small").tag(LyricsTextSize.small)
                Text("Medium").tag(LyricsTextSize.medium)
                Text("Large").tag(LyricsTextSize.large)
            } label: {
                Text("Text size")
                Text("How big the lyrics are in Now Playing.")
            }
            .tint(.primary)
            Picker(selection: $source) {
                Text("Automatic").tag(LyricsPreference.automatic)
                Text("LRCLib").tag(LyricsPreference.lrclib)
                Text("YouTube Music").tag(LyricsPreference.youTubeMusic)
            } label: {
                Text("Get lyrics from")
                Text("Automatic picks lyrics that move along with the song, when there are any.")
            }
            .tint(.primary)
        }
    }
}
