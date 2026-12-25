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

    /// Search's row opens its page with the cursor in the field; a search from there shows its results under the same
    /// field, and the row goes back to the start.
    @Test func searchHasAPageOfItsOwn() async throws {
        try await TestWindow.with(Self.small) { fonola in
            try await fonola.open("albums")
            try await fonola.press("Search")
            #expect(try await fonola.elements.all.contains { $0.role == "TextField" })
            _ = try await fonola.pageElements.control("Chill")   // a mood
            #expect(fonola.window.firstResponder is NSText, "ready to type")
            try await fonola.ask(["query": "queen"])
            _ = try await fonola.pageElements.control("Queen, Artist")
            _ = try await fonola.elements.control("Clear Search")
            try await fonola.press("Search")
            #expect(try await !fonola.pageElements.all.contains { $0.label.hasPrefix("Queen, Artist") })
            try await fonola.press("Back")
            #expect(try await fonola.title == "Albums")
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
                let row = try await fonola.elements.control("Liked Songs").frame
                #expect(row.minX == window.minX + (WindowChrome.sidebarFloats ? 18 : 10), "sidebar \(width), Up Next \(upNext)")
                let next = try await fonola.elements.control("Next").frame
                let more = try await fonola.elements.control("Volume").frame
                #expect(next.minX > row.maxX && more.maxX < window.maxX, "sidebar \(width), Up Next \(upNext)")
            }
        }
    }
}
