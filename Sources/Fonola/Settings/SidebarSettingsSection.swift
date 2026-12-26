import SwiftUI

/// Settings › Appearance › Sidebar: what it lists, each with a checkbox, as in Finder's settings.
struct SidebarSettingsSection: View {
    @AppStorage(HiddenSidebarEntries.key) private var hidden = HiddenSidebarEntries.standard

    /// Down the columns, in the sidebar's order.
    private static let columns: [[SidebarEntry]] = [
        [.liked, .songs, .albums, .artists], [.downloads, .history, .podcasts], [.allPlaylists, .playlists],
    ]

    var body: some View {
        Section("Sidebar") {
            VStack(alignment: .leading, spacing: 10) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Show in the sidebar")
                    Text("Home and Explore are always there. Hiding something removes nothing from your library.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                HStack(alignment: .top, spacing: 0) {
                    ForEach(Self.columns, id: \.self) { column in
                        VStack(alignment: .leading, spacing: 8) {
                            ForEach(column) { entry in
                                Toggle(isOn: $hidden[shows: entry]) {
                                    HStack(spacing: 6) {
                                        Image(systemName: entry.icon)
                                            .foregroundStyle(.tint)
                                            .frame(width: 18, height: 16)
                                            .accessibilityHidden(true)
                                        Text(entry.title)
                                    }
                                }
                                .toggleStyle(.checkbox)
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
            }
        }
    }
}
