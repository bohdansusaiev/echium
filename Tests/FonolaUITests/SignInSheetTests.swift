import AppKit
import SwiftUI
import Testing
import YTMKit
@testable import TestSupport
@testable import Fonola

extension WindowTests {
    /// Only the cover opened Now Playing in the floating bar and the sidebar's player: the name and the singer did nothing.
    @Test(arguments: PlayerStyle.allCases) func theSongsNameOpensNowPlaying(style: PlayerStyle) async throws {
        try await TestWindow.with(Self.small, player: style) { fonola in
            try await fonola.press("Song 1", on: "songs")
            let buttons = try await fonola.elements.all.filter { $0.role == "Button" }
            let name = try #require(buttons.last { $0.label.hasPrefix("Song 1, Artist 1") })
            name.press()
            try await fonola.settle()
            let shown = try await fonola.elements.all.map { $0.label }
            #expect(!shown.contains("Liked Songs"), "Now Playing covers the sidebar")
        }
    }

    /// A session that ended says so on a page of its own, with a way on, not in an alert.
    @Test func aSessionThatEndedAsksToSignInAgain() async throws {
        try await TestWindow.with(FakeYouTube.Library()) { fonola in
            fonola.account.fail("like a", YTMError.signedOut)
            let sheet = try await self.sheet(of: fonola)
            #expect(sheet.contains("Please sign in again"))
            #expect(sheet.contains("Not Now"))
        }
    }

    /// Any other problem still has its alert, and no sign-in sheet.
    @Test func anotherProblemDoesntAskToSignIn() async throws {
        try await TestWindow.with(FakeYouTube.Library()) { fonola in
            fonola.account.fail("like a", YTMError.http(status: 500, message: ""))
            let sheet = try await self.sheet(of: fonola)
            #expect(!sheet.contains("Please sign in again"))
        }
    }

    /// Opened for the first time with nobody signed in, Fonola says no account is needed; never again after that.
    @Test func theWelcomeShowsOnce() async throws {
        try await TestWindow.with(FakeYouTube.Library(), signedIn: false) { fonola in
            await fonola.account.restore()
            try await self.expect("Welcome to Fonola", in: fonola)
            #expect(UserDefaults.standard.bool(forKey: "welcomed"))
        }
        try await TestWindow.with(FakeYouTube.Library(), signedIn: false) { fonola in
            UserDefaults.standard.set(true, forKey: "welcomed")
            await fonola.account.restore()
            try await fonola.settle()
            #expect(fonola.window.attachedSheet == nil)
        }
    }

    /// ⌘Q did nothing while the tour was up: macOS doesn't quit an app with a sheet over its window, unless told to.
    @Test func theWelcomeLetsFonolaQuit() async throws {
        try await TestWindow.with(FakeYouTube.Library(), signedIn: false) { fonola in
            await fonola.account.restore()
            try await self.expect("Welcome to Fonola", in: fonola)
            #expect(fonola.window.attachedSheet?.preventsApplicationTerminationWhenModal == false)
        }
    }

    /// The tour goes on to its last page and back; what's picked in it is Settings' own, and it leads to signing in.
    @Test func theTourLeadsToSigningIn() async throws {
        try await TestWindow.with(FakeYouTube.Library(), signedIn: false) { fonola in
            await fonola.account.restore()
            try await self.expect("YouTube Music on your Mac", in: fonola)
            try await self.press("Continue", in: fonola)
            try await self.expect("Find anything", in: fonola)
            try await self.press("Continue", in: fonola)
            try await self.expect("Keep it playing", in: fonola)
            try await self.press("Back", in: fonola)
            try await self.expect("Find anything", in: fonola)
            try await self.press("Continue", in: fonola)
            try await self.expect("Keep it playing", in: fonola)
            try await self.press("Continue", in: fonola)
            try await self.expect("Make it yours", in: fonola)
            try await self.press("Player in the sidebar", in: fonola)
            #expect(UserDefaults.standard.string(forKey: "playerStyle") == "sidebar")
            try await self.press("Continue", in: fonola)
            try await self.expect("Your password goes only to Google, and your sign-in stays on this Mac", in: fonola)
            try await self.press("Sign In…", in: fonola)
            try await self.expect("Our promise", in: fonola)
        }
    }

    /// The page before Google's leads to everything Fonola connects to, and back.
    @Test func thePromiseLeadsToTheList() async throws {
        try await TestWindow.with(FakeYouTube.Library(), signedIn: false) { fonola in
            try await fonola.press("Sign In")
            try await self.expect("Our promise", in: fonola)
            try await self.press("What Fonola Connects To", in: fonola)
            try await self.expect("LRCLib", in: fonola)
            try await self.press("Back", in: fonola)
            try await self.expect("Our promise", in: fonola)
        }
    }

    private func expect(_ words: String, in fonola: TestWindow) async throws {
        var said = try await sheet(of: fonola)
        for _ in 0..<100 where !said.contains(words) {   // a page of the tour turns
            try await Task.sleep(for: .milliseconds(20))
            said = try await sheet(of: fonola)
        }
        #expect(said.contains(words))
    }

    /// What the sheet over the window says; it comes in on its own time.
    func sheet(of fonola: TestWindow) async throws -> String {
        // SwiftUI brings a sheet in only on a window that's shown: behind everything, and off the screen.
        if !fonola.window.isVisible {
            fonola.window.setFrameOrigin(NSPoint(x: -9000, y: -9000))
            fonola.window.orderBack(nil)
        }
        for _ in 0..<100 where fonola.window.attachedSheet == nil { try await Task.sleep(for: .milliseconds(20)) }
        try await fonola.settle()
        _ = try await fonola.elements   // SwiftUI makes a sheet's elements once something has asked for the window's
        let sheet = try #require(fonola.window.attachedSheet)
        return Element(object: sheet.contentView!).outline().joined(separator: "\n")
    }

    private func press(_ name: String, in fonola: TestWindow) async throws {
        let sheet = try #require(fonola.window.attachedSheet?.contentView)
        try Element(object: sheet).control(name).press()
        try await fonola.settle()
    }
}
