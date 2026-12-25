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
            try await fonola.press("Search")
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
            let chip = try await fonola.pageElements.control("queen").frame
            fonola.click(fonola.window.convertPoint(fromScreen: NSPoint(x: chip.midX, y: chip.midY)))
            try await fonola.settle()
            #expect(try await !fonola.pageElements.all.contains { $0.label == "Recent searches" })
        }
    }
}
