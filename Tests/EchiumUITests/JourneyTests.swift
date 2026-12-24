import AppKit
import Testing
import YTMKit
@testable import TestSupport
@testable import Echium

/// What people do, by clicking the window's own controls.
extension WindowTests {
    @Test func theSidebarGoesEverywhereAndBackComesBack() async throws {
        func title(_ row: String) -> String { row.replacing("All ", with: "") }
        try await TestWindow.with(Self.small) { echium in
            let pages = ["Explore", "All Playlists", "Songs", "Liked Songs", "Albums", "Artists", "Podcasts", "History", "Downloads"]
            for page in pages {
                try await echium.press(page)
                #expect(try await echium.title == title(page))
            }
            for page in pages.dropLast().reversed() {
                try await echium.press("Back")
                #expect(try await echium.title == title(page), "Back from the page after it")
            }
            try await echium.press("Forward")
            #expect(try await echium.title == "Playlists")
        }
    }

    /// Its page says Following, and Podcasts loses the show at once; YouTube Music is told of its playlist.
    @Test func unfollowingAPodcastTakesItOut() async throws {
        try await TestWindow.with(Self.small) { echium in
            try await echium.open("podcasts")
            try await echium.pageElements.control("Night Shift, Field Radio").press()
            try await echium.settle()
            #expect(try await echium.title == "Night Shift")
            try await echium.pageElements.control("Following").press()
            try await echium.settle()
            #expect(FakeYouTube.asked.contains("like/removelike PLnight"), "\(FakeYouTube.asked.suffix(3))")
            _ = try await echium.pageElements.control("Follow")
            #expect(echium.account.library.sections[.podcasts]?.map(\.title) == ["The Slow Machine"])
        }
    }

    @Test func aCardOpensItsPage() async throws {
        try await TestWindow.with(Self.small) { echium in
            try await echium.open("playlists")
            try await echium.pageElements.control("Playlist 2").press()
            try await echium.settle()
            #expect(FakeYouTube.asked.contains("browse VLPL2"))
            #expect(try await echium.title == "The Hits: '70s")
            try await echium.press("Back")
            #expect(try await echium.title == "Playlists")
        }
    }

    /// It opened as anyone's playlist, and half a second later as the account's own: the songs moved right for their
    /// handles, the name up for its description, and Edit and Sort squeezed the buttons.
    @Test func theAccountsOwnPlaylistStaysPutWhenItsReadAgain() async throws {
        try await TestWindow.with(Self.small) { echium in
            try await echium.open("VLOWN")
            try await echium.open("playlists")
            FakeYouTube.hold("browse VLOWN")
            defer { FakeYouTube.hold(nil) }
            try await echium.open("VLOWN")
            @MainActor func places() async throws -> [String] {
                try await echium.pageElements.all.filter { !$0.label.isEmpty }
                    .map { "\($0.role) \($0.label) \($0.frame)" }
            }
            let kept = try await places()
            #expect(kept.contains { $0.hasPrefix("Button") && $0.contains("Paused") || $0.hasPrefix("Heading") }, "\(kept)")
            FakeYouTube.hold(nil)
            try await echium.settle()
            #expect(FakeYouTube.asked.count { $0 == "browse VLOWN" } == 2)
            #expect(try await places() == kept)
        }
    }

    /// The pick reaches the page at once (with a dot in the setting's name, it didn't).
    @Test func sortingPlaylistsOrdersTheCovers() async throws {
        try await TestWindow.with(Self.small) { echium in
            try await echium.open("playlists")
            @MainActor func covers() async throws -> [String] {
                try await echium.pageElements.all.map { $0.label }.filter { $0.hasPrefix("Playlist ") }
            }
            let listed = try await covers()
            #expect(listed.count == 6)
            UserDefaults.standard.set("Z to A", forKey: "playlistsOrder")
            try await echium.settle()
            #expect(try await covers() == listed.reversed())
        }
    }

    /// In the order picked last time, all of them come, however many pages they're on. (The pick itself is macOS's menu,
    /// which a test can't open.)
    @Test(arguments: ["albums", "artists"]) func theLibraryOpensInTheOrderPicked(page: String) async throws {
        var library = Self.small
        library.pageSize = 2
        try await TestWindow.with(library) { echium in
            let name = page == "albums" ? "Album " : "Artist "
            @MainActor func cards() async throws -> [String] {
                try await echium.open(page)
                return try await echium.pageElements.all.filter { $0.role == "Button" && $0.label.hasPrefix(name) }.map { $0.label }
            }
            let saved = try await cards()
            #expect(saved.count == (page == "albums" ? library.albums : library.artists).count)
            try await echium.open("downloads")
            let section: LibrarySection = page == "albums" ? .albums : .artists
            UserDefaults.standard.set("Z to A", forKey: "librarySort." + section.rawValue)
            #expect(try await cards() == saved.reversed())
        }
    }

    /// What a save did, with its Undo, is said over Now Playing too.
    @Test func undoIsThereInNowPlaying() async throws {
        try await TestWindow.with(Self.small) { echium in
            try await echium.press("Song 1", on: "songs")
            try await echium.press("Open Now Playing")
            let song = try #require(echium.player.current)
            echium.account.saver.show(PlaylistChange(kind: .added, songs: [song], playlist: "Playlist 1"))
            _ = try await echium.elements.control("Undo")
            #expect(try await !echium.elements.all.contains { $0.label == "Liked Songs" }, "the sidebar is behind it")
        }
    }

    @Test func clickingASongPlaysTheListFromThere() async throws {
        try await TestWindow.with(Self.small) { echium in
            try await echium.press("Song 2", on: "songs")
            #expect(echium.player.current?.videoID == "song2")
            #expect(echium.player.queue.map(\.videoID) == ["song1", "song2", "song3", "song4", "song5"])
            try await echium.press("Next")
            #expect(echium.player.current?.videoID == "song3")
            _ = try await echium.elements.control("Song 3, Artist 1")   // the bar says what's playing
            try await echium.ask(["upNext": true])
            let upNext = try await echium.elements.all.map { $0.label }
            #expect(upNext.contains { $0.hasPrefix("Song 5") })
        }
    }

    /// Each click goes on to the next: off, all, one, off. In the bar and in Now Playing, which say so.
    @Test func repeatGoesRoundItsThreeStates() async throws {
        try await TestWindow.with(Self.small) { echium in
            try await echium.press("Song 1", on: "songs")
            for nowPlaying in [false, true] {
                if nowPlaying { try await echium.press("Open Now Playing") }
                #expect(try await echium.elements.control("Repeat").value == "Off")
                for repeats in [Repeat.all, .one, .off] {
                    try await echium.press("Repeat")
                    #expect(echium.player.repeats == repeats)
                    #expect(try await echium.elements.control("Repeat").value == repeats.name)
                }
            }
        }
    }

    @Test func likeFillsAtOnceAndReachesYouTube() async throws {
        try await TestWindow.with(Self.small) { echium in
            try await echium.press("Song 1", on: "songs")   // not among the liked ones
            #expect(!echium.account.likedIDs.contains("song1"))
            try await echium.press("Like")
            #expect(echium.account.likedIDs.contains("song1"))
            #expect(FakeYouTube.asked.contains("like/like song1"))
            try await echium.press("Remove from Liked Songs")
            #expect(!echium.account.likedIDs.contains("song1"))
        }
    }

    /// A playlist YouTube Music lists on two pages shows once: twice, it left a blank row.
    @Test func aPlaylistListedTwiceShowsOnce() async throws {
        var library = Self.small
        library.playlists.append(library.playlists[0])
        library.pageSize = 3
        try await TestWindow.with(library) { echium in
            let rows = try await echium.elements.all.filter { $0.role == "Button" && $0.label == "Playlist 1" }
            #expect(rows.count == 1)
            #expect(echium.account.playlists.count == 6)
        }
    }

    /// A page opens with what it had last time and loads it again behind it. Scrolled down by then, it stays there.
    @Test(arguments: libraryPages) func reloadingKeepsThePlace(page: String) async throws {
        var library = Self.library(of: 300)
        library.pageSize = 50
        try await TestWindow.with(library) { echium in
            try await echium.open(page)
            try await echium.open("downloads")
            NotificationCenter.default.post(name: .devUI, object: nil, userInfo: ["page": page])
            echium.window.layoutIfNeeded()
            let view = try #require(echium.page)
            try await unlessStuck("\(page) shows what it had") {
                while (view.documentView?.frame.height ?? 0) < 3000 {
                    try await Task.sleep(for: .milliseconds(1))
                    echium.window.layoutIfNeeded()
                }
            }
            try await echium.scroll(view, to: 0.8)
            let hidden = (view.documentView?.frame.height ?? 0) - view.contentView.bounds.height
            #expect(view.contentView.bounds.minY > hidden * 0.7, "it jumped up")
        }
    }
}
