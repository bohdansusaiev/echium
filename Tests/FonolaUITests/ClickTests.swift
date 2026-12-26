import AppKit
import Testing
@testable import TestSupport
@testable import Fonola

/// Real clicks, by the pointer's place in the window: what's laid over a control takes them, though VoiceOver's press
/// gets through.
extension WindowTests {
    /// Its text is 16 pt high in a capsule of 38: a click above, below or beside the text used to do nothing.
    @Test func theSearchFieldTakesAClickAnywhereInItsCapsule() async throws {
        try await TestWindow.with(Self.small) { fonola in
            fonola.looksLikeTheApp()
            looksActive()
            // On the screen, or SwiftUI passes clicks over; seen by nobody.
            fonola.window.alphaValue = 0
            fonola.window.orderBack(nil)
            fonola.account.searches.add("queen")
            try await fonola.press("Home")
            let field = try #require(fonola.searchField)
            let text = field.convert(field.bounds, to: nil)
            #expect(text.width > fonola.window.frame.width - 420, "the field is as wide as the page")
            for place in [NSPoint(x: text.midX, y: text.midY + 15), NSPoint(x: text.midX, y: text.midY - 15),
                          NSPoint(x: text.minX - 24, y: text.midY)] {
                fonola.window.makeFirstResponder(nil)
                #expect(field.currentEditor() == nil)
                fonola.click(place)
                try await fonola.settle()
                #expect(field.currentEditor() != nil, "a click at \(place), the text at \(text)")
            }
            // The list hangs over the page, and takes the clicks there; one beside it only closes it.
            let recent = try await fonola.elements.control("queen").frame
            fonola.click(NSPoint(x: text.maxX - 20, y: text.minY - 200))
            try await fonola.settle()
            #expect(field.currentEditor() == nil)
            #expect(try await !fonola.elements.all.contains { $0.label == "Clear Recent Searches" })
            _ = try await fonola.pageElements.control("Energize")   // the card under the click didn't open
            // Beside the text: before macOS 27 the text itself follows the pointer until the button is up, and waits for ever.
            fonola.click(NSPoint(x: text.midX, y: text.midY + 15))
            try await fonola.settle()
            fonola.click(fonola.window.convertPoint(fromScreen: NSPoint(x: recent.midX, y: recent.midY)))
            try await fonola.settle()
            #expect(field.stringValue == "queen")
        }
    }

    /// The square after the last playlist makes a new one.
    @Test func newPlaylistIsTheLastSquare() async throws {
        try await TestWindow.with(Self.small) { fonola in
            try await fonola.open("playlists")
            let card = try await fonola.pageElements.control("New Playlist")
            let last = try await fonola.pageElements.control("Playlist 6, Owner • 12 songs").frame
            #expect(card.frame.minX > last.maxX || card.frame.maxY <= last.minY)
            #expect(abs(card.frame.width - last.width) < 1)
            card.press()
            let sheet = try await self.sheet(of: fonola)
            #expect(sheet.contains("Create"), "\(sheet)")
        }
    }

    /// The strip over the sidebar's rows is its title bar. The rows' scroll view reaches up under it, and took the
    /// presses: only the last few points at the sidebar's edge moved the window.
    @Test func theSidebarsTopMovesTheWindow() async throws {
        try await TestWindow.with(Self.small) { fonola in
            fonola.looksLikeTheApp()
            for page in ["home", "albums"] {
                try await fonola.open(page)
                let window = try #require(fonola.window.contentView?.superview), top = window.frame.height
                for x in stride(from: 90.0, to: 236, by: 12) {
                    for y in [6.0, 20, 34, 44] {
                        let hit = window.hitTest(NSPoint(x: x, y: top - y))
                        #expect(hit.map { "\(type(of: $0))" } == "DragView", "\(page): \(x), \(y) from the top")
                    }
                }
                let home = try await fonola.elements.control("Home").frame   // the first row still takes its clicks
                let row = window.hitTest(NSPoint(x: home.midX - fonola.window.frame.minX,
                                                 y: home.maxY - fonola.window.frame.minY - 2))
                #expect(row.map { "\(type(of: $0))" } != "DragView")
            }
        }
    }
}
