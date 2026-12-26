import Testing
@testable import YTMKit
@testable import Fonola

@MainActor struct SearchMenuTests {
    private func playlist(_ id: String, _ title: String? = nil) -> ShelfItem {
        .playlist(PlaylistCard(browseID: id, title: title ?? id, subtitle: "Playlist", thumbnails: []))
    }

    private func sections(_ typed: String, scope: SearchScope = .everywhere, recent: [String] = [],
                          local: [MusicHit] = [], queries: [String] = [], online: [ShelfItem] = [],
                          isFinal: Bool = true) -> [SearchMenu.Section] {
        SearchMenu.sections(for: typed, in: SearchContext(scope: scope), recent: recent, local: local,
                            answer: SearchSuggestions(queries: queries, hits: online), isFinal: isFinal)
    }

    @Test func aFewOfEachAndNothingTwice() {
        let local = [MusicHit(item: playlist("a"), inLibrary: true, downloaded: true),
                     MusicHit(item: playlist("b"), inLibrary: true, downloaded: false)]
        let found = sections("p", recent: ["past"], local: local, queries: ["Past", "P", "p1", "p2"],
                             online: ["c", "a", "b", "c", "d", "e", "f"].map { playlist($0) })
        #expect(found.map(\.title) == ["Best match", "Searches", "In Your Library", "YouTube Music"])
        #expect(found.map(\.rows) == [
            [.hit(playlist("c"))],
            [.search("past", known: true), .search("p1", known: false)],
            [.hit(playlist("a"), downloaded: true), .hit(playlist("b"))],
            [.hit(playlist("d")), .hit(playlist("e")), .hit(playlist("f"))],
        ])
    }

    @Test func theBestMatchIsTheVeryNameThenOnesOwn() {
        let mine = MusicHit(item: playlist("mine", "Queen of Peace"), inLibrary: true, downloaded: false)
        let queen = playlist("queen", "Queen"), other = playlist("other", "Bohemian Rhapsody")
        func best(_ typed: String, _ online: [ShelfItem], isFinal: Bool = true) -> [SearchMenu.Row]? {
            sections(typed, local: [mine], online: online, isFinal: isFinal).first { $0.title == "Best match" }?.rows
        }
        #expect(best("queen", [other, queen]) == [.hit(queen)])
        #expect(best("que", [queen]) == [.hit(mine.item)])
        #expect(best("peace", [other]) == [.hit(other)])
        // Before YouTube Music has answered, a guess would only be swapped for another.
        #expect(best("peace", [], isFinal: false) == nil)
    }

    @Test func whatsOnThisMacGoesUnderTheResultsPagesNames() {
        let local = [MusicHit(item: playlist("a"), inLibrary: true, downloaded: false),
                     MusicHit(item: playlist("b"), inLibrary: false, downloaded: true),
                     MusicHit(item: playlist("c"), inLibrary: false, downloaded: false, fromHistory: true)]
        #expect(sections("z", local: local, isFinal: false).map(\.title)
                == ["In Your Library", "In Downloads", "In History"])
    }

    @Test func localScopes() {
        let local = [MusicHit(item: playlist("a"), inLibrary: true, downloaded: true)]
        for (scope, title) in [(SearchScope.library, "In Your Library"), (.downloads, "In Downloads"),
                               (.liked, "In Liked Songs")] {
            #expect(!SearchMenu.allowsOnline(SearchContext(scope: scope)))
            let found = sections("a", scope: scope, recent: ["past"], local: local, queries: ["p1"], online: [playlist("b")])
            #expect(found.map(\.title) == ["Searches", title])
            #expect(found.map(\.rows.count) == [1, 1])
        }
    }

    @Test func withNothingFoundTheWordsCanStillBeSearchedFor() {
        #expect(sections("zzz").flatMap(\.rows) == [.search("zzz", known: false)])
        #expect(sections("zzz", isFinal: false).isEmpty)
    }
}
