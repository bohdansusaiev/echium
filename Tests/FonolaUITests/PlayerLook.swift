import AppKit
import SwiftUI
import Testing
@testable import TestSupport
@testable import Fonola

extension WindowTests {
    /// Pictures of the player in each of its places, on songs with covers of their own, for a look:
    /// `PLAYER=<folder> swift test --filter playerLook`.
    @Test(.enabled(if: ProcessInfo.processInfo.environment["PLAYER"] != nil), arguments: PlayerStyle.allCases)
    func playerLook(style: PlayerStyle) async throws {
        typealias Capture = @convention(c) (CGRect, UInt32, UInt32, UInt32) -> Unmanaged<CGImage>?
        let capture = unsafeBitCast(dlsym(dlopen(nil, RTLD_NOW), "CGWindowListCreateImage"), to: Capture.self)
        let folder = ProcessInfo.processInfo.environment["PLAYER"]!
        looksActive()
        let songs: [(name: String, colors: [NSColor], at: Double)] = [
            ("sunset", [.systemOrange, .systemPink, .systemIndigo], 0.34), ("sea", [.systemTeal, .systemBlue], 0.6),
            ("black", [.black, .black], 0.5), ("white", [.white, .white], 0.5), ("end", [.systemGreen, .systemYellow], 1)]
        for (n, song) in songs.enumerated() where style == .bar || n == 0 {
            try await TestWindow.with(Self.small, scrollBars: .overlay, player: style) { fonola in
                let window = fonola.window
                let cover = png(NSImage(size: NSSize(width: 226, height: 226), flipped: false) { rect in
                    NSGradient(colors: song.colors)?.draw(in: rect, angle: -45)
                    return true
                }.cgImage(forProposedRect: nil, context: nil, hints: nil)!)
                FakeYouTube.covers.withLock { $0[song.name] = cover }
                window.styleMask = [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView]
                window.titlebarAppearsTransparent = true
                var item = QueueItem(videoID: "song1", title: "Don't Be so Serious", artist: "Low Roar")
                (item.artworkURL, item.duration) = (URL(string: "https://lh3.googleusercontent.com/\(song.name)"), 373)
                fonola.player.restore(SavedQueue(items: [item], index: 0, position: 373 * song.at, source: "Chill Mix"))
                try await fonola.open("albums")
                window.level = NSWindow.Level(Int(CGWindowLevelForKey(.desktopIconWindow)) + 1)
                window.ignoresMouseEvents = true
                window.orderBack(nil)
                NotificationCenter.default.post(name: NSWindow.didBecomeKeyNotification, object: window)
                @MainActor func shoot(_ name: String) async throws {
                    for dark in [false, true] {
                        window.appearance = NSAppearance(named: dark ? .darkAqua : .aqua)
                        try await fonola.settle()
                        try await Task.sleep(for: .milliseconds(700))
                        let image = try #require(capture(.null, 8, UInt32(window.windowNumber), 1)?.takeRetainedValue())
                        try png(image).write(to: URL(
                            filePath: "\(folder)/\(style)-\(song.name)-\(name)-\(dark ? "dark" : "light").png"))
                    }
                }
                for width in style == .bar && n == 0 ? [1200, 640] : [1200] {
                    window.setFrame(NSRect(x: 100, y: 100, width: width, height: 700), display: true)
                    try await shoot("\(width)")
                }
                if style == .sidebar {
                    try await fonola.press("Volume")
                    try await shoot("volume")
                    try await fonola.press("Close Volume")
                    UserDefaults.standard.set(true, forKey: SidebarPlayerCard.detailedKey)
                    try await shoot("detailed")
                }
                if n == 0 {
                    try await fonola.ask(["sidebar": false])
                    try await shoot("no-sidebar")
                }
            }
        }
    }

    /// Windows look as the one in use does, though they're behind the others: macOS greys the controls in the rest.
    func looksActive() {
        for name in ["isKeyWindow", "isMainWindow", "hasKeyAppearance", "hasMainAppearance", "_hasActiveAppearance"] {
            if let method = class_getInstanceMethod(NSWindow.self, NSSelectorFromString(name)) {
                let yes: @convention(block) (AnyObject) -> Bool = { _ in true }
                method_setImplementation(method, imp_implementationWithBlock(yes))
            }
        }
    }

    private func png(_ image: CGImage) -> Data {
        NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:])!
    }

    /// The players' animations frame by frame, each frame named by its milliseconds: Now Playing and Up Next opening and
    /// closing, and the volume. `MOTION=<folder> swift test --filter playerMotion`.
    /// Dark with `MOTION_DARK=1`.
    @Test(.enabled(if: ProcessInfo.processInfo.environment["MOTION"] != nil), arguments: PlayerStyle.allCases)
    func playerMotion(style: PlayerStyle) async throws {
        typealias Capture = @convention(c) (CGRect, UInt32, UInt32, UInt32) -> Unmanaged<CGImage>?
        let capture = unsafeBitCast(dlsym(dlopen(nil, RTLD_NOW), "CGWindowListCreateImage"), to: Capture.self)
        let folder = ProcessInfo.processInfo.environment["MOTION"]!
        looksActive()
        try await TestWindow.with(Self.small, scrollBars: .overlay, animates: true, player: style) { fonola in
            let window = fonola.window
            let cover = png(NSImage(size: NSSize(width: 226, height: 226), flipped: false) { rect in
                NSGradient(colors: [.systemOrange, .systemPink, .systemIndigo])?.draw(in: rect, angle: -45)
                return true
            }.cgImage(forProposedRect: nil, context: nil, hints: nil)!)
            FakeYouTube.covers.withLock { $0["motion"] = cover }
            var item = QueueItem(videoID: "song1", title: "Don't Be so Serious", artist: "Low Roar")
            (item.artworkURL, item.duration) = (URL(string: "https://lh3.googleusercontent.com/motion"), 373)
            fonola.player.restore(SavedQueue(items: [item], index: 0, position: 120, source: "Chill Mix"))
            try await fonola.open("VLOWN")
            window.level = NSWindow.Level(Int(CGWindowLevelForKey(.desktopIconWindow)) + 1)
            window.ignoresMouseEvents = true
            let isDark = ProcessInfo.processInfo.environment["MOTION_DARK"] != nil
            window.appearance = NSAppearance(named: isDark ? .darkAqua : .aqua)
            window.setFrame(NSRect(x: 100, y: 100, width: 1200, height: 700), display: true)
            window.orderBack(nil)
            try await fonola.settle()
            try await Task.sleep(for: .seconds(1))
            @MainActor func film(_ name: String, _ act: () async throws -> Void) async throws {
                let start = ContinuousClock.now
                var frames: [(ms: Int, image: CGImage)] = []
                try await act()
                while start.duration(to: .now) < .milliseconds(900) {
                    let ms = Int(start.duration(to: .now) / .milliseconds(1))
                    if let image = capture(.null, 8, UInt32(window.windowNumber), 1 << 4)?.takeRetainedValue() {
                        frames.append((ms, image))
                    }
                    try await Task.sleep(for: .milliseconds(8))
                }
                for frame in frames {
                    let time = String(format: "%04d", frame.ms)
                    try png(frame.image).write(to: URL(filePath: "\(folder)/\(style)-\(name)-\(time).png"))
                }
                try await Task.sleep(for: .milliseconds(300))
            }
            @MainActor func tell(_ what: [String: Any]) {
                NotificationCenter.default.post(name: .devUI, object: nil, userInfo: what)
            }
            try await film("1-open") { tell(["nowPlaying": true]) }
            try await film("2-close") { tell(["nowPlaying": false]) }
            try await film("3-next") { tell(["upNext": true]) }
            try await film("4-nextclose") { tell(["upNext": false]) }
            try await film("7-hidesidebar") { tell(["sidebar": false]) }
            try await film("8-showsidebar") { tell(["sidebar": true]) }
            fonola.player.volume = style == .bar ? 1 : 0   // the handle at either end
            try await film("5-volume") { try await fonola.elements.control("Volume").press() }
            try await film("6-volumeclose") { try await fonola.elements.control("Close Volume").press() }
        }
    }
}
