import AppKit
import SwiftUI
import Testing
import YTMKit
@testable import TestSupport
@testable import Echium

extension WindowTests {
    /// Only the cover opened Now Playing in the floating bar and the sidebar's player: the name and the singer did nothing.
    @Test(arguments: PlayerStyle.allCases) func theSongsNameOpensNowPlaying(style: PlayerStyle) async throws {
        try await TestWindow.with(Self.small, player: style) { echium in
            try await echium.press("Song 1", on: "songs")
            let buttons = try await echium.elements.all.filter { $0.role == "Button" }
            let name = try #require(buttons.last { $0.label.hasPrefix("Song 1, Artist 1") })
            name.press()
            try await echium.settle()
            let shown = try await echium.elements.all.map { $0.label }
            #expect(!shown.contains("Liked Songs"), "Now Playing covers the sidebar")
        }
    }

    /// A session that ended says so on a page of its own, with a way on, not in an alert.
    @Test func aSessionThatEndedAsksToSignInAgain() async throws {
        try await TestWindow.with(FakeYouTube.Library()) { echium in
            echium.account.fail("like a", YTMError.signedOut)
            let sheet = try await self.sheet(of: echium)
            #expect(sheet.contains("Please sign in again"))
            #expect(sheet.contains("Not Now"))
        }
    }

    /// Any other problem still has its alert, and no sign-in sheet.
    @Test func anotherProblemDoesntAskToSignIn() async throws {
        try await TestWindow.with(FakeYouTube.Library()) { echium in
            echium.account.fail("like a", YTMError.http(status: 500, message: ""))
            let sheet = try await self.sheet(of: echium)
            #expect(!sheet.contains("Please sign in again"))
        }
    }

    /// Opened for the first time with nobody signed in, Echium says no account is needed; never again after that.
    @Test func theWelcomeShowsOnce() async throws {
        try await TestWindow.with(FakeYouTube.Library(), signedIn: false) { echium in
            await echium.account.restore()
            try await self.expect("Welcome to Echium", in: echium)
            #expect(UserDefaults.standard.bool(forKey: "welcomed"))
        }
        try await TestWindow.with(FakeYouTube.Library(), signedIn: false) { echium in
            UserDefaults.standard.set(true, forKey: "welcomed")
            await echium.account.restore()
            try await echium.settle()
            #expect(echium.window.attachedSheet == nil)
        }
    }

    /// The page before Google's leads to everything Echium connects to, and back.
    @Test func thePromiseLeadsToTheList() async throws {
        try await TestWindow.with(FakeYouTube.Library(), signedIn: false) { echium in
            try await echium.press("Sign In")
            try await self.expect("Our promise", in: echium)
            try await self.press("What Echium Connects To", in: echium)
            try await self.expect("LRCLib", in: echium)
            try await self.press("Back", in: echium)
            try await self.expect("Our promise", in: echium)
        }
    }

    private func expect(_ words: String, in echium: TestWindow) async throws {
        let said = try await sheet(of: echium)
        #expect(said.contains(words))
    }

    /// What the sheet over the window says; it comes in on its own time.
    private func sheet(of echium: TestWindow) async throws -> String {
        // SwiftUI brings a sheet in only on a window that's shown: behind everything, and off the screen.
        if !echium.window.isVisible {
            echium.window.setFrameOrigin(NSPoint(x: -9000, y: -9000))
            echium.window.orderBack(nil)
        }
        for _ in 0..<100 where echium.window.attachedSheet == nil { try await Task.sleep(for: .milliseconds(20)) }
        try await echium.settle()
        let sheet = try #require(echium.window.attachedSheet)
        return Element(object: sheet.contentView!).outline().joined(separator: "\n")
    }

    private func press(_ name: String, in echium: TestWindow) async throws {
        let sheet = try #require(echium.window.attachedSheet?.contentView)
        try Element(object: sheet).control(name).press()
        try await echium.settle()
    }
}
