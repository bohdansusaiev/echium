import SwiftUI

/// What can be hidden from the sidebar (Settings › Appearance › Sidebar, or a right-click on it): all but Home and
/// Explore. Only its row goes: whatever else leads to its page still does, and search still finds what's in it.
/// The raw values are saved, so they never change.
enum SidebarEntry: String, CaseIterable, Identifiable {
    case songs, liked, albums, artists, podcasts, history, downloads, allPlaylists
    /// The playlists themselves, one row each.
    case playlists

    /// The most used first.
    static let library: [Self] = [.liked, .songs, .albums, .artists, .downloads, .history, .podcasts]

    var id: Self { self }

    var title: LocalizedStringKey {
        switch self {
        case .songs: "Songs"
        case .liked: "Liked Songs"
        case .albums: "Albums"
        case .artists: "Artists"
        case .podcasts: "Podcasts"
        case .history: "History"
        case .downloads: "Downloads"
        case .allPlaylists: "All Playlists"
        case .playlists: "Your Playlists"
        }
    }

    var icon: String {
        switch self {
        case .songs: "music.note"
        case .liked: "hand.thumbsup"
        case .albums: "opticaldisc"
        case .artists: "person"
        case .podcasts: "mic"
        case .history: "clock"
        case .downloads: "arrow.down.to.line"
        case .allPlaylists: "square.grid.2x2"
        case .playlists: "music.note.list"
        }
    }
}

extension SidebarEntry {
    /// The page its row opens; the playlists have one each.
    var page: SidebarItem? {
        switch self {
        case .songs: .allSongs
        case .liked: .liked
        case .albums: .albums
        case .artists: .artists
        case .podcasts: .podcasts
        case .history: .history
        case .downloads: .downloads
        case .allPlaylists: .playlists
        case .playlists: nil
        }
    }
}

/// The entries hidden from the sidebar, saved by name with commas between. Names this version doesn't know, from a
/// newer one, are kept and otherwise ignored.
struct HiddenSidebarEntries: RawRepresentable, Equatable {
    static let key = "hiddenSidebarItems"

    /// Until the person picks for themselves: what's used least is out of the way.
    static let standard = HiddenSidebarEntries(rawValue: "history,podcasts")

    private var names: [String]

    init(rawValue: String = "") {
        names = rawValue.split(separator: ",").map(String.init)
    }

    var rawValue: String { names.joined(separator: ",") }

    subscript(shows entry: SidebarEntry) -> Bool {
        get { !names.contains(entry.rawValue) }
        set {
            names.removeAll { $0 == entry.rawValue }
            if !newValue { names.append(entry.rawValue) }
        }
    }

    func shown(of entries: [SidebarEntry]) -> [SidebarEntry] { entries.filter { self[shows: $0] } }
}

/// A sidebar row's right-click menu, or the menu of the sidebar itself: how to hide things, and get them back.
struct SidebarEntryMenu: View {
    var entry: SidebarEntry?
    @AppStorage(HiddenSidebarEntries.key) private var hidden = HiddenSidebarEntries.standard
    @AppStorage("settingsTab") private var settingsTab = SettingsView.Pane.general
    @Environment(\.openSettings) private var openSettings

    var body: some View {
        if let entry {
            Button("Hide from Sidebar", systemImage: "eye.slash") {
                withMotion(.snappy(duration: 0.2)) { hidden[shows: entry] = false }
            }
            Divider()
        }
        Button("Sidebar Settings…", systemImage: "gearshape") {
            settingsTab = .appearance
            openSettings()
        }
    }
}
