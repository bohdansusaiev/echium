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
}
