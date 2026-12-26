import Foundation
import Testing
import YTMKit
@testable import Fonola

@MainActor
struct RecentSearchesTests {
    private let queen = RecentSearch.item(.artist(ArtistCard(browseID: "UC1", name: "Queen", subtitle: "Artist",
                                                             thumbnails: [])))

    /// Newest first, eight at most, a search run again moves up rather than repeating, and typing
    /// narrows them to those with the typed text in them. Kept per account, across launches.
    @Test func newestFirstAndNarrowedByTyping() throws {
        let database = try AppDatabase()
        let recent = RecentSearches()
        recent.load(from: database)
        for query in ["one", "bonobo", "two", "three", "Marsh", "einaudi", " ", "queen", "daft punk", "MARSH ", "air"] {
            recent.add(query)
        }
        #expect(recent.matching("") == ["air", "MARSH", "daft punk", "queen", "einaudi", "three", "two", "bonobo"])
        #expect(recent.matching("mar") == ["MARSH"])
        #expect(recent.matching("x").isEmpty)

        let reopened = RecentSearches()
        reopened.load(from: database)
        #expect(reopened.all == recent.all, "they're there after a relaunch")
        reopened.scope(to: "another account")
        #expect(reopened.all.isEmpty, "another account has its own")

        reopened.add("Beyoncé")
        reopened.add("BEYONCÉ")
        let again = RecentSearches()
        again.load(from: database)
        again.scope(to: "another account")
        #expect(again.matching("") == ["BEYONCÉ"], "once, whatever the case, past ASCII too")
    }

    /// What was opened is kept whole, for its cover and its page, and takes the place of its name typed.
    @Test func whatWasOpenedTakesThePlaceOfItsName() throws {
        let database = try AppDatabase()
        let recent = RecentSearches()
        recent.load(from: database)
        recent.scope(to: "me")
        recent.add("air")
        recent.add("queen")
        recent.add(queen)
        #expect(recent.all == [queen, .words("air")])
        #expect(try database.searches(for: "me", limit: 9) == [queen, .words("air")])
        #expect(recent.matching("q").isEmpty, "the menu while typing has only words searched for")
    }

    @Test func oneGoesOrAllOfThem() throws {
        let database = try AppDatabase()
        let recent = RecentSearches()
        recent.load(from: database)
        recent.scope(to: "me")
        for query in ["air", "marsh"] { recent.add(query) }
        recent.add(queen)
        recent.remove(queen)
        #expect(recent.all == [.words("marsh"), .words("air")])
        #expect(try database.searches(for: "me", limit: 9) == recent.all)
        recent.scope(to: "another account")
        recent.add("theirs")
        recent.removeAll()
        #expect(recent.all.isEmpty)
        recent.scope(to: "me")
        #expect(recent.all.count == 2, "another account's stay")
    }

    /// One saved by a newer Fonola, of a kind this one doesn't know, is still its name.
    @Test func whatCantBeReadIsStillItsName() throws {
        let database = try AppDatabase()
        try database.addSearch(queen, for: "", keeping: 9)
        try database.run("UPDATE recent_search SET item = '{\"station\":{}}'", [])
        #expect(try database.searches(for: "", limit: 9) == [.words("Queen")])
    }
}
