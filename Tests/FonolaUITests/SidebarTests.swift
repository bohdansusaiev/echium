import AppKit
import Testing
@testable import TestSupport
@testable import Fonola

extension WindowTests {
    /// Too narrow for both, the window keeps the page; the sidebar is back with the room, unless it was hidden by hand.
    @Test func theSidebarComesAndGoesWithTheWindowsWidth() async throws {
        let narrow = NSSize(width: 900, height: 700), wide = NSSize(width: 1280, height: 800)
        try await TestWindow.with(Self.small) { fonola in
            try await fonola.open("albums")
            for _ in 0..<2 {
                try await fonola.resize(narrow)
                _ = try await fonola.elements.control("Show Sidebar")
                try await fonola.resize(wide)
                _ = try await fonola.elements.control("Liked Songs")
                #expect(try await !fonola.elements.all.contains { $0.label == "Show Sidebar" })
            }
            try await fonola.ask(["sidebar": false])   // View › Hide Sidebar
            try await fonola.resize(narrow)
            try await fonola.resize(wide)
            _ = try await fonola.elements.control("Show Sidebar")
        }
    }

    /// ⌘F opens Home with the cursor in its field; what a search from there finds shows under the same field, and
    /// Home's row, or the field's ⓧ, goes back to Home itself. Back goes to what was found.
    @Test func searchIsOnHome() async throws {
        try await TestWindow.with(Self.small) { fonola in
            try await fonola.open("explore")
            try await fonola.pressFind()
            #expect(fonola.window.firstResponder is NSText, "ready to type")
            _ = try await fonola.pageElements.control("Energize")   // Home's, still there
            for leave in ["Home", "Clear Search"] {
                try await fonola.ask(["query": "queen"])
                _ = try await fonola.pageElements.control("Queen, Artist")
                #expect(fonola.searchField?.stringValue == "queen")
                try await fonola.press(leave)
                #expect(try await !fonola.pageElements.all.contains { $0.label.hasPrefix("Queen, Artist") }, "\(leave)")
                _ = try await fonola.pageElements.control("Energize")
                #expect(fonola.searchField?.stringValue.isEmpty == true)
            }
            try await fonola.goBack()
            _ = try await fonola.pageElements.control("Queen, Artist")
        }
    }

    /// The recent searches hang under the empty field while the cursor's in it: what was opened from a search is among
    /// them. ↑, ↓, Return and Escape go through them; each can go.
    @Test func recentSearchesHangUnderTheField() async throws {
        try await TestWindow.with(Self.small) { fonola in
            let list = { try await fonola.elements.all.contains { $0.label == "Clear Recent Searches" } }
            try await fonola.open("home")
            fonola.account.searches.add("daft punk")
            try await fonola.settle()
            #expect(try await !list(), "Home opens without the cursor in the field")
            try await fonola.ask(["query": "queen"])
            try await fonola.pageElements.control("Queen, Artist").press()
            try await fonola.settle()
            #expect(fonola.account.searches.all.map(\.name) == ["Queen", "daft punk"])
            try await fonola.pressFind()
            #expect(try await list())

            let field = try #require(fonola.searchField)
            @MainActor func press(_ key: Selector) async throws {
                (field.currentEditor() as? NSTextView)?.doCommand(by: key)
                try await fonola.settle()
            }
            try await press(#selector(NSResponder.moveDown(_:)))
            try await press(#selector(NSResponder.moveDown(_:)))
            try await press(#selector(NSResponder.insertNewline(_:)))
            #expect(field.stringValue == "daft punk", "searched for again")
            #expect(try await !list())
            try await fonola.press("Clear Search")
            #expect(try await list(), "the field's empty again")
            try await fonola.press("Remove Queen")
            #expect(fonola.account.searches.all.map(\.name) == ["daft punk"])
            try await press(#selector(NSResponder.cancelOperation(_:)))
            #expect(try await !list())
            #expect(field.currentEditor() == nil, "Escape leaves the field")
            try await fonola.pressFind()
            try await fonola.press("Clear Recent Searches")
            #expect(fonola.account.searches.all.isEmpty)
            #expect(try await !list())
        }
    }

    /// ⌘F on Liked Songs looks there, until Home is left.
    @Test func searchLooksWhereItWasPressed() async throws {
        try await TestWindow.with(Self.small) { fonola in
            try await fonola.open("liked")
            try await fonola.pressFind()
            #expect(fonola.searchField?.placeholderString == "Search Liked Songs")
            try await fonola.press("Albums")
            try await fonola.press("Home")
            #expect(fonola.searchField?.placeholderString == "Songs, albums, artists")
        }
    }

    /// Folded, the playlists are out of the sidebar, their heading isn't, and the next launch remembers.
    @Test func thePlaylistsFoldAway() async throws {
        try await TestWindow.with(Self.small) { fonola in
            try await fonola.open("albums")
            _ = try await fonola.elements.control("Playlist 1")
            try await fonola.press("Hide Playlists")
            let folded = try await fonola.elements
            #expect(!folded.outline().contains { $0.contains("Playlist 1") || $0.contains("All Playlists") })
            #expect(UserDefaults.standard.object(forKey: "sidebarShowsPlaylists") as? Bool == false)
            try await fonola.press("Show Playlists")
            _ = try await fonola.elements.control("Playlist 1")
        }
    }

    /// Dragged wide in a narrow window, the sidebar stays where it is: the floating bar didn't fit beside it, and
    /// pushed everything off the left edge.
    @Test func aWideSidebarStaysInANarrowWindow() async throws {
        let size = NSSize(width: 981, height: 652)
        try await TestWindow.with(Self.small, size: size, player: .bar) { fonola in
            try await fonola.open("albums")
            for (width, upNext) in [(420.0, false), (420, true), (244, true), (300, false)] {
                UserDefaults.standard.set(width, forKey: "sidebarWidth")
                try await fonola.ask(["upNext": upNext])
                let window = fonola.window.frame
                if upNext {   // no room for both, and the bar between them: the sidebar steps aside until it goes
                    _ = try await fonola.elements.control("Show Sidebar")
                    let more = try await fonola.elements.control("Volume").frame
                    #expect(try await fonola.elements.control("Autoplay").frame.minX > more.maxX, "sidebar \(width)")
                    continue
                }
                let row = try await fonola.elements.control("Liked Songs").frame
                #expect(row.minX == window.minX + (WindowChrome.sidebarFloats ? 18 : 10), "sidebar \(width), Up Next \(upNext)")
                let next = try await fonola.elements.control("Next").frame
                let more = try await fonola.elements.control("Volume").frame
                #expect(next.minX > row.maxX && more.maxX < window.maxX, "sidebar \(width), Up Next \(upNext)")
            }
        }
    }
}
