import AppKit
import Testing
@testable import TestSupport
@testable import Fonola

extension WindowTests {
    private func playing(_ style: PlayerStyle = .bar, animates: Bool = false,
                         _ body: (TestWindow) async throws -> Void) async throws {
        try await TestWindow.with(Self.small, scrollBars: .overlay, animates: animates, player: style) { fonola in
            let songs = (1...3).map { QueueItem(videoID: "song\($0)", title: "Song \($0)", artist: "Artist") }
            fonola.player.restore(SavedQueue(items: songs, index: 0, position: 10, source: nil))
            try await fonola.settle()
            try await body(fonola)
        }
    }

    /// A thumbs down says what's thought of a song, not to stop it.
    @Test func aDislikedSongPlaysOn() async throws {
        try await playing { fonola in
            try await fonola.press("Dislike")
            #expect(fonola.account.dislikedIDs == ["song1"])
            #expect(fonola.player.current?.videoID == "song1")
        }
    }

    /// In every player: the button opens the slider over itself, and the slider's own speaker closes it.
    @Test(arguments: PlayerStyle.allCases) func theVolumeOpensOverItsButton(style: PlayerStyle) async throws {
        try await playing(style) { fonola in
            try await volumeOpensOverItsButton(fonola)
        }
    }

    private func volumeOpensOverItsButton(_ fonola: TestWindow) async throws {
        let button = try await fonola.elements.control("Volume").frame
        try await fonola.press("Volume")
        let speaker = try await fonola.elements.control("Close Volume").frame
        #expect(abs(speaker.midX - button.midX) < 1 && abs(speaker.midY - button.midY) < 1, "\(speaker) over \(button)")
        try await fonola.press("Close Volume")
        #expect(try await !fonola.elements.all.contains { $0.label == "Close Volume" })
    }

    /// The player at the top of the window is gone. Whoever had it, or never chose, has the floating bar; their other
    /// settings are as they left them, and what's saved stays for an older Fonola.
    @Test func theToolbarPlayerIsTheFloatingBarNow() async throws {
        try await playing(.sidebar) { fonola in
            let defaults = UserDefaults.standard
            defaults.set("green", forKey: "accent")
            for saved in ["toolbar", nil, "a newer one"] {
                defaults.set("sidebar", forKey: "playerStyle")
                try await fonola.settle()
                #expect(try await !hasFloatingBar(fonola))
                defaults.set(saved, forKey: "playerStyle")
                try await fonola.settle()
                #expect(try await hasFloatingBar(fonola), "\(saved ?? "nothing saved")")
                #expect(defaults.string(forKey: "playerStyle") == saved)
                #expect(defaults.string(forKey: "accent") == "green")
            }
        }
    }

    /// The sidebar's player has the essentials, the rest by a switch in Settings.
    @Test func theSidebarPlayersDetailsAreASetting() async throws {
        try await playing(.sidebar) { fonola in
            for detailed in [false, true, false] {
                UserDefaults.standard.set(detailed, forKey: SidebarPlayerCard.detailedKey)
                try await fonola.settle()
                let labels = try await fonola.elements.all.map(\.label)
                #expect(labels.count { $0 == "Volume" } == 1)
                #expect(labels.count { $0 == "Up Next" } == 1)
                for name in ["Lyrics", "Dislike"] { #expect(labels.contains(name) == detailed, "\(name)") }
            }
        }
    }

    /// The sidebar's player goes with the sidebar, hidden or for want of room. The floating bar has it meanwhile, its
    /// volume too, and there is never more than one.
    @Test(arguments: [false, true]) func aHiddenSidebarLeavesThePlayer(animates: Bool) async throws {
        try await playing(.sidebar, animates: animates) { fonola in
            #expect(try await !hasFloatingBar(fonola))
            try await fonola.ask(["sidebar": false])
            #expect(try await hasFloatingBar(fonola))
            try await volumeOpensOverItsButton(fonola)
            try await fonola.press("Show Sidebar")
            #expect(try await !hasFloatingBar(fonola))
            try await volumeOpensOverItsButton(fonola)
            try await fonola.resize(NSSize(width: 900, height: 800))
            #expect(try await hasFloatingBar(fonola))
        }
    }

    /// Whether the one player there is runs along the bottom, to the window's right half.
    private func hasFloatingBar(_ fonola: TestWindow) async throws -> Bool {
        let volumes = try await fonola.elements.all.filter { $0.role == "Button" && $0.label == "Volume" }
        #expect(volumes.count == 1)
        return try #require(volumes.first).frame.midX > fonola.window.frame.midX
    }
}
