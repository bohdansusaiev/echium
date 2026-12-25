import AppKit
import Testing
@testable import TestSupport
@testable import Fonola

/// Every page as VoiceOver would read it, against the text in Outlines/. A button gone, renamed or moved shows as a
/// line that changed. When it was meant to: `FONOLA_RECORD=1 swift test --filter outline`, and commit what changed.
extension WindowTests {
    static let small = FakeYouTube.Library(
        playlists: (1...6).map { .init(id: "VLPL\($0)", title: "Playlist \($0)", subtitle: "Owner • \($0 * 2) songs") },
        songs: (1...5).map(song), liked: (3...9).map(song),
        albums: (1...4).map { .init(id: "MPREb_\($0)", title: "Album \($0)", subtitle: "Artist • 200\($0)") },
        artists: (1...3).map { .init(id: "UC\($0)", title: "Artist \($0)", subtitle: "\($0 * 2) songs") },
        podcasts: [.init(id: "MPSPPLnight", title: "Night Shift", subtitle: "Field Radio"),
                   .init(id: "MPSPPLslow", title: "The Slow Machine", subtitle: "Ada Brandt")],
        episodes: [.init(id: "ep1", title: "The clock that lied", show: "The Slow Machine", date: "Dec 24", length: "42 min"),
                   .init(id: "ep2", title: "Why we sleep badly", show: "Night Shift", date: "Dec 23", length: "50 min", heard: 40),
                   .init(id: "ep3", title: "The smell of rain", show: "Night Shift", date: "Dec 16", length: "1 hr 4 min"),
                   .init(id: "ep4", title: "The longest experiment", show: "Night Shift", date: "Dec 2", length: "33 min",
                         heard: 100)])

    nonisolated private static func song(_ n: Int) -> FakeYouTube.Song {
        .init(id: "song\(n)", title: "Song \(n)", artist: "Artist \(n % 2)", album: "Album", length: "3:0\(n)")
    }

    @Test func outlineOfTheBarAndSidebar() async throws {
        try await TestWindow.with(Self.small) { fonola in
            try await fonola.open("albums")
            expectOutline("window", try await fonola.elements)
            try await fonola.ask(["upNext": true])
            try await fonola.press("Song 1", on: "songs")
            expectOutline("window-playing", try await fonola.elements)
        }
    }

    /// The player in each of its places, with a song in it: its controls, in a wide window and a narrow one. At these
    /// heights as many playlists fit in a sidebar that floats (macOS 26) as in one that reaches the edges (macOS 27).
    @Test(arguments: PlayerStyle.allCases) func outlineOfThePlayer(style: PlayerStyle) async throws {
        try await TestWindow.with(Self.small, size: NSSize(width: 1280, height: 822), player: style) { fonola in
            try await fonola.open("songs")
            try await fonola.pageElements.control("Song 1").press()
            try await fonola.open("albums")
            expectOutline("player-\(style)", try await fonola.elements)
            try await fonola.resize(NSSize(width: 980, height: 720))
            expectOutline("player-\(style)-narrow", try await fonola.elements)
        }
    }

    @Test func outlineOfNowPlaying() async throws {
        try await TestWindow.with(Self.small) { fonola in
            try await fonola.press("Song 1", on: "songs")
            try await fonola.press("Open Now Playing")
            expectOutline("now-playing", try await fonola.elements)
        }
    }

    /// Search has one of its own, `outlineOfSearch`.
    @Test(arguments: libraryPages + otherPages.filter { $0 != "search" }) func outline(page: String) async throws {
        try await TestWindow.with(Self.small) { fonola in
            try await fonola.open(page)
            expectOutline(page, try await fonola.pageElements)
        }
    }

    @Test(arguments: ["podcasts", "MPSPPLnight"]) func outlineOfPodcasts(page: String) async throws {
        try await TestWindow.with(Self.small) { fonola in
            try await fonola.open(page)
            expectOutline(page == "podcasts" ? page : "podcast", try await fonola.pageElements)
        }
    }

    @Test func outlineOfNowPlayingWithAPodcast() async throws {
        try await TestWindow.with(Self.small) { fonola in
            try await fonola.open("podcasts")
            try await fonola.pageElements.control("The clock that lied").press()
            try await fonola.settle()
            expectOutline("window-podcast", try await fonola.elements)
            try await fonola.press("Open Now Playing")
            expectOutline("now-playing-podcast", try await fonola.elements)
        }
    }

    @Test func outlineOfSearch() async throws {
        try await TestWindow.with(Self.small) { fonola in
            try await fonola.press("Search")
            expectOutline("search-start", try await fonola.pageElements)
            try await fonola.ask(["query": "queen"])
            expectOutline("search", try await fonola.pageElements)
        }
    }

    @Test(arguments: ["albums", "playlists", "songs", "history"]) func outlineSignedOut(page: String) async throws {
        try await TestWindow.with(Self.small, signedIn: false) { fonola in
            try await fonola.open(page)
            expectOutline("signed-out-\(page)", try await fonola.elements)
        }
    }

    private func expectOutline(_ name: String, _ element: Element, sourceLocation: SourceLocation = #_sourceLocation) {
        let file = URL(filePath: #filePath).deletingLastPathComponent().appending(path: "Outlines/\(name).txt")
        let lines = element.outline().map { $0.replacing(/GOOD (MORNING|AFTERNOON|EVENING)/, with: "GOOD EVENING") }
        if ProcessInfo.processInfo.environment["FONOLA_RECORD"] != nil {
            #expect(throws: Never.self, sourceLocation: sourceLocation) {
                try Data((lines.joined(separator: "\n") + "\n").utf8).write(to: file)
            }
            return
        }
        let before = (try? String(contentsOf: file, encoding: .utf8))?.split(separator: "\n").map(String.init) ?? []
        let changes = lines.difference(from: before).map { change in
            switch change {
            case .remove(let line, let text, _): "- \(line + 1): \(text)"
            case .insert(let line, let text, _): "+ \(line + 1): \(text)"
            }
        }
        #expect(changes.isEmpty, "\(name) changed:\n\(changes.joined(separator: "\n"))", sourceLocation: sourceLocation)
    }
}
