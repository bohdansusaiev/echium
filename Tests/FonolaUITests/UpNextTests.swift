import AppKit
import Testing
@testable import TestSupport
@testable import Fonola

extension WindowTests {
    /// At the window's side from its top, the player ending where it begins, wherever the player is.
    @Test(arguments: PlayerStyle.allCases) func upNextStandsAtTheWindowsEdge(style: PlayerStyle) async throws {
        try await TestWindow.with(Self.small, player: style) { fonola in
            fonola.looksLikeTheApp()
            try await fonola.open("liked")
            try await fonola.press("Song 5", on: "liked")
            try await fonola.ask(["upNext": true])
            let window = fonola.window.frame, inset = WindowChrome.sidebarInset
            let autoplay = try await fonola.elements.control("Autoplay").frame
            let crossfade = try await fonola.elements.control("Crossfade").frame
            #expect(abs(crossfade.maxX - (window.maxX - inset - 12)) < 1)
            #expect(abs(window.maxY - autoplay.midY - WindowChrome.buttonsLine) < 1, "in line with the window's buttons")
            #expect(abs(autoplay.width - crossfade.width) < 1 && autoplay.midY == crossfade.midY)
            #expect(try await fonola.elements.control("Volume").frame.maxX < autoplay.minX)
            // Closed by the player's button, or its own where the player has none.
            let closes = try await fonola.elements.all.contains { $0.label == "Close Up Next" }
            #expect(closes == (style == .sidebar))
            try await fonola.press(closes ? "Close Up Next" : "Up Next")
            #expect(try await !fonola.elements.all.contains { $0.label == "Crossfade" })
        }
    }

    /// Its switches and Clear do what they say.
    @Test func upNextsSwitchesAndClear() async throws {
        try await TestWindow.with(Self.small) { fonola in
            try await fonola.open("liked")
            try await fonola.press("Song 5", on: "liked")
            try await fonola.ask(["upNext": true])
            let player = fonola.player, wasOn = player.autoplay
            #expect(!player.settings.enabled)
            try await fonola.press("Crossfade")
            #expect(player.settings.enabled)
            try await fonola.press("Autoplay")
            #expect(player.autoplay != wasOn)
            player.autoplay = false
            #expect(player.queue.count > (player.index ?? 0) + 1)
            try await fonola.press("Clear")
            #expect(player.queue.count == (player.index ?? 0) + 1)
        }
    }
}
