import AppKit
import Testing
@testable import TestSupport
@testable import Fonola

/// Pages been to before: there at once, and where they were left.
extension WindowTests {
    nonisolated private static let pagesLeft: [String] = {
        let pages = ["liked", "albums", "MPREb_1", "UC1", "explore"]
        // Home's lazy stack guesses the heights it hasn't shown before macOS 27.
        if #available(macOS 27, *) { return pages + ["home"] }
        return pages
    }()

    @Test(arguments: pagesLeft)
    func backIsAtOnceAndWhereItWas(page: String) async throws {
        var library = Self.library(of: 300)
        library.pageSize = 50
        library.moreHome = 12   // enough to scroll, and nothing more to ask for
        try await TestWindow.with(library, size: NSSize(width: 900, height: 330)) { fonola in
            try await fonola.open(page)
            let view = try #require(fonola.page)
            let top = view.contentView.bounds.minY
            try await fonola.scroll(view, to: 0.6)
            let left = view.contentView.bounds.minY
            #expect(left > top + 10, "it scrolls")
            try await fonola.open("downloads")
            let asked = FakeYouTube.asked.count { $0.hasPrefix("browse") }
            PagePlace.trace = []
            try await fonola.goBack()
            let back = try #require(fonola.page).contentView.bounds.minY
            #expect(abs(back - left) < 2, "left at \(left), back at \(back): \(PagePlace.trace.joined(separator: " | "))")
            if page != "liked", page != "albums" {   // these two read their lists again on each visit
                #expect(FakeYouTube.asked.count { $0.hasPrefix("browse") } == asked, "nothing to wait for")
            }
            // Gone to anew, not back to, it starts at its top.
            try await fonola.open("downloads")
            try await fonola.open(page)
            #expect(abs(try #require(fonola.page).contentView.bounds.minY - top) < 2)
        }
    }

    /// Home builds its shelves one after another, but not on the way Back: its top would show for a moment.
    @Test(.enabled(if: pagesLeft.contains("home"))) func backToHomeShowsNothingElseFirst() async throws {
        var library = Self.small
        library.moreHome = 12
        try await TestWindow.with(library) { fonola in
            try await fonola.open("home")
            let view = try #require(fonola.page)
            try await fonola.scroll(view, to: 0.6)
            let left = view.contentView.bounds.minY
            try await fonola.open("MPREb_1")
            try await fonola.elements.control("Back").press()
            var seen: [CGFloat] = []
            for _ in 0..<15 {
                fonola.window.layoutIfNeeded()
                if let page = fonola.page, page.documentView?.frame.height ?? 0 > 0 {
                    seen.append(page.contentView.bounds.minY)
                }
                try await Task.sleep(for: .milliseconds(4))
            }
            // The first is from before the page has a height to scroll in.
            #expect(seen.dropFirst().allSatisfy { abs($0 - left) < 2 }, "left at \(left), then \(seen)")
        }
    }

    /// Another account's pages never show in this one's.
    @Test func pagesGoWithTheirAccount() {
        let store = PageStore()
        let era = store.era
        store.keep(.init(page: "one", read: .now), as: .artist("UC1"), era: era)
        #expect(store.page(.artist("UC1"), as: String.self)?.page == "one")
        store.forgetAll()
        #expect(store.page(.artist("UC1"), as: String.self) == nil)
        store.keep(.init(page: "late", read: .now), as: .artist("UC1"), era: era)
        #expect(store.page(.artist("UC1"), as: String.self) == nil, "a page left open from before the switch")
    }

    @Test func theLongestUnusedPagesGoFirst() {
        let store = PageStore()
        for n in 0..<40 { store.keep(.init(page: n, read: .now), as: .artist("\(n)"), era: store.era) }
        #expect(store.page(.artist("9"), as: Int.self) == nil)
        #expect(store.page(.artist("10"), as: Int.self)?.page == 10)
    }

    @Test func onlyFingersAcrossSwipe() {
        func swipes(_ moves: [(CGFloat, CGFloat)], back: Bool = true, forward: Bool = false) -> Bool {
            var intent = SwipeIntent()
            return moves.enumerated().reduce(false) {
                intent.isSwipe(began: $1.offset == 0, across: $1.element.0, along: $1.element.1, canGoBack: back,
                               canGoForward: forward) || $0
            }
        }
        #expect(swipes([(0, 0), (2, 0), (6, 1)]))
        #expect(!swipes([(0, 3), (20, 0)]), "scrolling that drifts sideways")
        #expect(!swipes([(-8, 0)]), "nothing to go Forward to")
        #expect(swipes([(-8, 0)], forward: true))
        #expect(!swipes([(8, 0)], back: false))
    }
}
