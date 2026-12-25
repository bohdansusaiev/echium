import AppKit
import Testing
@testable import TestSupport
@testable import Echium

extension WindowTests {
    private func playing(_ style: PlayerStyle = .bar, _ body: (TestWindow) async throws -> Void) async throws {
        try await TestWindow.with(Self.small, scrollBars: .overlay, player: style) { echium in
            let songs = (1...3).map { QueueItem(videoID: "song\($0)", title: "Song \($0)", artist: "Artist") }
            echium.player.restore(SavedQueue(items: songs, index: 0, position: 10, source: nil))
            try await echium.settle()
            try await body(echium)
        }
    }

    /// A thumbs down says what's thought of a song, not to stop it.
    @Test func aDislikedSongPlaysOn() async throws {
        try await playing { echium in
            try await echium.press("Dislike")
            #expect(echium.account.dislikedIDs == ["song1"])
            #expect(echium.player.current?.videoID == "song1")
        }
    }

    /// In every player: the button opens the slider over itself, and the slider's own speaker closes it.
    @Test(arguments: PlayerStyle.allCases) func theVolumeOpensOverItsButton(style: PlayerStyle) async throws {
        try await playing(style) { echium in
            let button = try await echium.elements.control("Volume").frame
            try await echium.press("Volume")
            let speaker = try await echium.elements.control("Close Volume").frame
            #expect(abs(speaker.midX - button.midX) < 1 && abs(speaker.midY - button.midY) < 1,
                    "\(speaker) over \(button)")
            try await echium.press("Close Volume")
            #expect(try await !echium.elements.all.contains { $0.label == "Close Volume" })
        }
    }
}
