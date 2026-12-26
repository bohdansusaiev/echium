#if DEBUG
import SwiftUI

/// The dev harness's `ui` tool driving the main window (a page, Up Next, Now Playing, a search), and the
/// window's moves noted in its timeline. Apart from RootView's body, whose one long chain the CI compiler
/// couldn't type-check in time.
struct DevWindowHooks: ViewModifier {
    @Binding var selection: SidebarItem
    @Binding var showsSidebar: Bool
    @Binding var showsUpNext: Bool
    @Binding var showsNowPlaying: Bool
    @Binding var query: String
    let submittedQuery: String
    let search: () -> Void
    let travel: PageTravel

    func body(content: Content) -> some View {
        content
            .background { if E2E.isOn { E2EWindow() } }
            .onReceive(NotificationCenter.default.publisher(for: .devUI)) { note in handle(note.userInfo ?? [:]) }
            .onChange(of: selection, initial: true) { DevTrace.note("page: \(selection)") }
            .onChange(of: submittedQuery) { DevTrace.note("search: \(submittedQuery)") }
            .onChange(of: showsNowPlaying) { DevTrace.note("Now Playing \(showsNowPlaying ? "opened" : "closed")") }
            .onChange(of: showsUpNext) { DevTrace.note("Up Next \(showsUpNext ? "opened" : "closed")") }
    }

    private static let pages: [String: SidebarItem] = [
        "home": .home, "playlists": .playlists, "allSongs": .allSongs, "songs": .allSongs,
        "liked": .liked, "explore": .explore, "history": .history, "downloads": .downloads,
        "albums": .albums, "artists": .artists, "podcasts": .podcasts,
    ]

    /// A click as the mouse makes one: through the app's own events, past whatever watches them.
    static func click(x: Double, y: Double) {
        let window = NSApp.windows.first { $0.identifier?.rawValue.hasPrefix("main") == true }
        guard let main = window else { return }
        for type in [NSEvent.EventType.leftMouseDown, .leftMouseUp] {
            let event = NSEvent.mouseEvent(
                with: type, location: NSPoint(x: x, y: main.frame.height - y), modifierFlags: [],
                timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: main.windowNumber, context: nil,
                eventNumber: 0, clickCount: 1, pressure: 1)
            if let event { NSApp.postEvent(event, atStart: false) }
        }
    }

    private func handle(_ ask: [AnyHashable: Any]) {
        if let name = ask["page"] as? String {
            if let page = Self.pages[name] {
                selection = page
            } else if ["VL", "MPRE", "MPSP"].contains(where: name.hasPrefix) {
                selection = .collection(name)
            } else if name.hasPrefix("UC") {
                selection = .artist(name)
            }
        }
        if ask["go"] as? String == "back" { travel.goBack() }
        if ask["go"] as? String == "forward" { travel.goForward() }
        if let shows = ask["sidebar"] as? Bool { showsSidebar = shows }
        if let open = ask["upNext"] as? Bool { showsUpNext = open }
        if let open = ask["nowPlaying"] as? Bool { showsNowPlaying = open }
        if let tab = ask["tab"] as? String { UserDefaults.standard.set(tab, forKey: "nowPlayingTab") }
        if let typed = ask["query"] as? String {   // typed in the search field, then Return
            query = typed
            search()
        }
    }
}
#endif
