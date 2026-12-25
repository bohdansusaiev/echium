import AppKit
import SwiftUI
import Testing
@testable import TestSupport
@testable import Echium

extension WindowTests {
    private func hide(_ entries: [SidebarEntry], and others: String = "") {
        let names = entries.map(\.rawValue) + (others.isEmpty ? [] : [others])
        UserDefaults.standard.set(names.joined(separator: ","), forKey: HiddenSidebarEntries.key)
    }

    /// The sidebar's rows and headings, top to bottom.
    private func sidebar(_ echium: TestWindow) async throws -> [String] {
        _ = try await echium.elements
        return Element(object: try #require(echium.sidebar)).all
            .filter { ["Button", "Heading"].contains($0.role) }.map(\.label)
    }

    /// What's hidden goes, and a section's heading with the last thing in it; Search and Home always stay.
    @Test func hiddenEntriesLeaveTheSidebar() async throws {
        try await TestWindow.with(Self.small) { echium in
            try await echium.open("songs")
            let everything = try await sidebar(echium)
            hide([.podcasts, .albums], and: "audiobooks")
            try await echium.settle()
            #expect(try await sidebar(echium) == everything.filter { !["Podcasts", "Albums"].contains($0) })
            hide(SidebarEntry.library)
            try await echium.settle()
            let withoutLibrary = try await sidebar(echium)
            #expect(Array(withoutLibrary.prefix(4)) == ["Search", "Home", "Explore", "Playlists"])
            hide([.playlists])
            try await echium.settle()
            let withoutPlaylists = try await sidebar(echium)
            #expect(withoutPlaylists.contains("All Playlists") && !withoutPlaylists.contains("Playlist 1"))
            hide(SidebarEntry.allCases)
            try await echium.settle()
            #expect(try await sidebar(echium) == ["Search", "Home"])
            hide([])
            try await echium.settle()
            #expect(try await sidebar(echium) == everything)
        }
    }

    /// The page that's open stays when its row is hidden, still opens, and Back comes back to it.
    @Test func aHiddenPageStillOpens() async throws {
        try await TestWindow.with(Self.small) { echium in
            try await echium.open("albums")
            hide([.albums, .podcasts])
            try await echium.settle()
            #expect(try await echium.title == "Albums")
            _ = try await echium.pageElements.control("Album 1")
            try await echium.open("podcasts")
            #expect(try await echium.title == "Podcasts")
            try await echium.press("Back")
            #expect(try await echium.title == "Albums")
        }
    }

    /// Hiding asks YouTube Music for nothing.
    @Test func hidingAsksForNothing() async throws {
        try await TestWindow.with(Self.small) { echium in
            try await echium.open("songs")
            let asked = FakeYouTube.asked.count
            hide(SidebarEntry.allCases)
            try await echium.settle()
            hide([])
            try await echium.settle()
            #expect(FakeYouTube.asked.count == asked)
        }
    }

    /// A right-click hides that row, and anywhere in the sidebar leads to the settings that bring it back.
    @Test func aRightClickHidesARow() async throws {
        try await TestWindow.with(Self.small) { echium in
            let hidden = { UserDefaults.standard.string(forKey: HiddenSidebarEntries.key) }
            let menu = try #require(try await echium.menu(on: "Podcasts"))
            #expect(menu.items.map(\.title) == ["Hide from Sidebar", "", "Sidebar Settings…"])
            menu.performActionForItem(at: 0)
            try await echium.settle()
            #expect(hidden() == "podcasts")
            #expect(try await !sidebar(echium).contains("Podcasts"))
            #expect(try await echium.menu(on: "Home")?.items.map(\.title) == ["Sidebar Settings…"])
            #expect(try await echium.menu(on: "Playlist 1")?.items.contains { $0.title == "Sidebar Settings…" } == false)
        }
    }

    /// Downloading works signed out, so what's downloaded is in the sidebar then too, unless it's hidden.
    @Test func downloadsAreThereSignedOut() async throws {
        try await TestWindow.with(Self.small, signedIn: false) { echium in
            #expect(try await !sidebar(echium).contains("Downloads"))
            try await echium.hasDownloaded(["Kept Song"])
            #expect(try await Array(sidebar(echium).prefix(5)) == ["Search", "Home", "Explore", "Library", "Downloads"])
            try await echium.press("Downloads")
            #expect(try await echium.title == "Downloads")
            #expect(try await echium.pageElements.all.contains { $0.label.contains("Kept Song") || $0.value == "Kept Song" })
            hide([.downloads])
            try await echium.settle()
            #expect(try await !sidebar(echium).contains { ["Library", "Downloads"].contains($0) })
            #expect(try await echium.title == "Downloads")
        }
    }

    /// Settings › Appearance › Sidebar: a checkbox for each, on until it's hidden.
    @Test func theSettingsHideAndBringBack() async throws {
        try await TestWindow.with(Self.small) { echium in
            let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 620, height: 900), styleMask: [.titled],
                                  backing: .buffered, defer: false)
            window.isReleasedWhenClosed = false
            defer { window.close() }
            window.contentView = NSHostingView(rootView: AppearancePane())
            @MainActor func checkbox(_ name: String) async throws -> Element {
                _ = try await echium.elements
                window.layoutIfNeeded()
                let all = Element(object: window.contentView!).all
                return try #require(all.first { $0.role == "CheckBox" && $0.label == name }, "\(all.map(\.label))")
            }
            #expect(try await checkbox("Podcasts").value == "1")
            try await checkbox("Podcasts").press()
            #expect(try await !sidebar(echium).contains("Podcasts"))
            #expect(try await checkbox("Podcasts").value == "0")
            try await checkbox("Podcasts").press()
            #expect(try await sidebar(echium).contains("Podcasts"))
        }
    }
}

private extension TestWindow {
    /// The menu a right-click on a row would open.
    func menu(on name: String) async throws -> NSMenu? {
        let row = try await elements.control(name).frame
        let point = window.convertPoint(fromScreen: NSPoint(x: row.midX, y: row.midY))
        let event = try #require(NSEvent.mouseEvent(with: .rightMouseDown, location: point, modifierFlags: [], timestamp: 0,
                                                    windowNumber: window.windowNumber, context: nil, eventNumber: 0,
                                                    clickCount: 1, pressure: 1))
        let content = try #require(window.contentView)
        var view = content.hitTest(content.superview?.convert(point, from: nil) ?? point)
        while let next = view {
            if let menu = next.menu(for: event) {
                menu.delegate?.menuNeedsUpdate?(menu)
                return menu
            }
            view = next.superview
        }
        return nil
    }
}
