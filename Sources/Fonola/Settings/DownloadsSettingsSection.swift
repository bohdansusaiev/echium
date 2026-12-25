import AppKit
import SwiftUI
import WidgetShared

/// Settings › Playback › Downloads: where songs are saved, and what's saved with them.
struct DownloadsSettingsSection: View {
    @AppStorage(DownloadFolder.key) private var folder = DownloadFolder.standard.path(percentEncoded: false)
    @AppStorage("downloadLyrics") private var savesLyrics = true
    @AppStorage("keepPlaylistsDownloaded") private var keepsPlaylists = true

    var body: some View {
        Section("Downloads") {
            LabeledContent {
                HStack {
                    Text(abbreviatedPath(folder))
                        .lineLimit(1)
                        .truncationMode(.middle)
                        .foregroundStyle(.secondary)
                    Button("Choose…", action: chooseFolder)
                }
            } label: {
                Text("Save songs to")
            }
            Toggle(isOn: $savesLyrics) {
                Text("Save lyrics with each song")
                Text("So you can read them without internet too.")
            }
            Toggle(isOn: $keepsPlaylists) {
                Text("Keep downloaded playlists up to date")
                Text("When a playlist gets a new song, Fonola downloads it too.")
            }
        }
    }

    private func chooseFolder() {
        let panel = NSOpenPanel()
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.canCreateDirectories = true
        panel.directoryURL = URL(filePath: folder, directoryHint: .isDirectory)
        panel.prompt = "Choose"
        if panel.runModal() == .OK, let url = panel.url { DownloadFolder.choose(url) }
    }
}
