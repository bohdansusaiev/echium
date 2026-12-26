import AppKit
import Testing
@testable import TestSupport
@testable import Fonola

/// The search panel under the field, on Home and Explore.
extension WindowTests {
    @Test func searchPanelStandsOnTheFieldsLines() async throws {
        try await TestWindow.with(Self.small) { fonola in
            for page in ["home", "explore"] {
                fonola.account.searches.removeAll()
                fonola.account.searches.add("queen live")
                try await fonola.open(page)
                try await fonola.type("queen")
                let elements = try await fonola.elements
                let clear = try elements.control("Clear Search").frame, remove = try elements.control("Remove queen live").frame
                #expect(abs(clear.midX - remove.midX) < 0.5, "\(page): the ×s are one above the other")
                #expect(clear.size == remove.size)
                // The text of the row starts after the panel's side, a cover and the gap: so does the field's.
                let row = try elements.control("queen live").frame, field = try #require(fonola.searchField)
                let text = fonola.window.convertToScreen(field.convert(field.bounds, to: nil)).minX + SearchField.textInset
                #expect(abs(row.minX - 8 + SearchPanel.inset + SearchPanel.picture + SearchPanel.gap - text) < 0.5, "\(page)")
                #expect(row.minY < clear.minY, "the list is under the field")
            }
        }
    }

    /// The first row is the best match, ↓ and Return open it, and Escape closes the list before it empties the field.
    @Test func searchPanelAnswersToTheKeys() async throws {
        try await TestWindow.with(Self.small) { fonola in
            try await fonola.open("home")
            try await fonola.type("marsh")
            let labels = try await fonola.elements.all.map(\.label)
            let best = try #require(labels.firstIndex(of: "Best match"))
            #expect(labels[best + 1].hasPrefix("Marsh,"))
            try await fonola.press(key: #selector(NSResponder.cancelOperation(_:)))
            #expect(try await !fonola.elements.all.contains { $0.label == "Best match" })
            #expect(fonola.searchField?.stringValue == "marsh")
            try await fonola.press(key: #selector(NSResponder.cancelOperation(_:)))
            #expect(fonola.searchField?.stringValue.isEmpty == true)

            try await fonola.type("marsh")
            try await fonola.press(key: #selector(NSResponder.moveDown(_:)))
            try await fonola.press(key: #selector(NSResponder.insertNewline(_:)))
            #expect(fonola.account.searches.all.first?.name == "Marsh", "opened, not searched for")
            #expect(try await !fonola.elements.all.contains { $0.label == "Best match" })
        }
    }

    /// Explore's field searches as Home's does, and the results are Home's.
    @Test func exploreSearchesToo() async throws {
        try await TestWindow.with(Self.small) { fonola in
            try await fonola.open("explore")
            try await fonola.pressFind()
            _ = try await fonola.pageElements.control("See all")   // Explore's, still there
            try await fonola.type("queen")
            (fonola.searchField?.target as? SearchField.Editor)?.submit(NSTextField())
            try await fonola.settle()
            _ = try await fonola.pageElements.control("Queen, Artist")
            #expect(fonola.searchField?.stringValue == "queen")
        }
    }

    /// A click anywhere else in the window closes the search, as in Music: only one on the page did. It does its own job too.
    @Test func aClickOutsideClosesTheSearch() async throws {
        try await TestWindow.with(Self.small) { fonola in
            fonola.looksLikeTheApp()
            looksActive()
            // On the screen, or SwiftUI passes clicks over; seen by nobody.
            fonola.window.alphaValue = 0
            fonola.window.orderBack(nil)
            try await fonola.press("Song 1", on: "songs")
            try await fonola.open("home")
            let window = fonola.window.frame
            @MainActor func middle(_ name: String) async throws -> NSPoint {
                let frame = try await fonola.elements.control(name).frame
                return NSPoint(x: frame.midX - window.minX, y: frame.midY - window.minY)
            }
            let account = try await middle("Account"), like = try await middle("Shuffle")
            let places = [("the sidebar, under its rows", NSPoint(x: account.x, y: account.y + 60)),
                          ("the sidebar, above its rows", NSPoint(x: 160, y: window.height - 5)),
                          ("the player, between its buttons", NSPoint(x: like.x - 40, y: like.y))]
            for (name, place) in places {
                try await fonola.type("song")
                #expect(try await isSearching(fonola), "\(name): it opened")
                try await fonola.clickHeardBySearch(place, sends: name != "the sidebar, above its rows")
                #expect(try await !isSearching(fonola), "\(name)")
                #expect(fonola.searchField?.currentEditor() == nil, "\(name): the cursor's still in the field")
            }
            try await fonola.type("song")
            try await fonola.clickHeardBySearch(try await middle("Explore"))
            #expect(try await fonola.pageElements.all.contains { $0.role == "Heading" && $0.label == "Explore" })
            #expect(try await !isSearching(fonola))
        }
    }

    /// One in it doesn't: the rows are there for a click.
    @Test func aClickInTheSearchKeepsIt() async throws {
        try await TestWindow.with(Self.small) { fonola in
            fonola.looksLikeTheApp()
            try await fonola.open("home")
            try await fonola.type("song")
            let field = try #require(fonola.searchField), frame = field.convert(field.bounds, to: nil)
            try await fonola.clickHeardBySearch(NSPoint(x: frame.midX, y: frame.minY - 24))   // the first heading
            #expect(try await isSearching(fonola))
        }
    }

    private func isSearching(_ fonola: TestWindow) async throws -> Bool {
        try await fonola.elements.all.contains { $0.label == "Search suggestions" }
    }
}
