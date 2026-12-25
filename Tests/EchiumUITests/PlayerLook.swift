import AppKit
import SwiftUI
import Testing
@testable import TestSupport
@testable import Echium

extension WindowTests {
    /// Pictures of the player in each of its places, on songs with covers of their own, for a look:
    /// `PLAYER=<folder> swift test --filter playerLook`.
    @Test(.enabled(if: ProcessInfo.processInfo.environment["PLAYER"] != nil), arguments: PlayerStyle.allCases)
    func playerLook(style: PlayerStyle) async throws {
        typealias Capture = @convention(c) (CGRect, UInt32, UInt32, UInt32) -> Unmanaged<CGImage>?
        let capture = unsafeBitCast(dlsym(dlopen(nil, RTLD_NOW), "CGWindowListCreateImage"), to: Capture.self)
        let folder = ProcessInfo.processInfo.environment["PLAYER"]!
        for name in ["isKeyWindow", "isMainWindow", "hasKeyAppearance", "hasMainAppearance", "_hasActiveAppearance"] {
            if let method = class_getInstanceMethod(NSWindow.self, NSSelectorFromString(name)) {
                let yes: @convention(block) (AnyObject) -> Bool = { _ in true }
                method_setImplementation(method, imp_implementationWithBlock(yes))
            }
        }
        let songs: [(name: String, colors: [NSColor], at: Double)] = [
            ("sunset", [.systemOrange, .systemPink, .systemIndigo], 0.34), ("sea", [.systemTeal, .systemBlue], 0.6),
            ("black", [.black, .black], 0.5), ("white", [.white, .white], 0.5), ("end", [.systemGreen, .systemYellow], 1)]
        for (n, song) in songs.enumerated() where style == .bar || n == 0 {
            try await TestWindow.with(Self.small, scrollBars: .overlay, player: style) { echium in
                let window = echium.window
                let cover = png(NSImage(size: NSSize(width: 226, height: 226), flipped: false) { rect in
                    NSGradient(colors: song.colors)?.draw(in: rect, angle: -45)
                    return true
                }.cgImage(forProposedRect: nil, context: nil, hints: nil)!)
                FakeYouTube.covers.withLock { $0[song.name] = cover }
                window.styleMask = [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView]
                window.titlebarAppearsTransparent = true
                var item = QueueItem(videoID: "song1", title: "Don't Be so Serious", artist: "Low Roar")
                (item.artworkURL, item.duration) = (URL(string: "https://lh3.googleusercontent.com/\(song.name)"), 373)
                echium.player.restore(SavedQueue(items: [item], index: 0, position: 373 * song.at, source: "Chill Mix"))
                try await echium.open("albums")
                window.level = NSWindow.Level(Int(CGWindowLevelForKey(.desktopIconWindow)) + 1)
                window.ignoresMouseEvents = true
                window.orderBack(nil)
                NotificationCenter.default.post(name: NSWindow.didBecomeKeyNotification, object: window)
                for width in style == .bar && n == 0 ? [1200, 640] : [1200] {
                    window.setFrame(NSRect(x: 100, y: 100, width: width, height: 700), display: true)
                    for dark in [false, true] {
                        window.appearance = NSAppearance(named: dark ? .darkAqua : .aqua)
                        try await echium.settle()
                        try await Task.sleep(for: .milliseconds(700))
                        let image = try #require(capture(.null, 8, UInt32(window.windowNumber), 1)?.takeRetainedValue())
                        try png(image).write(to: URL(
                            filePath: "\(folder)/\(style)-\(song.name)-\(width)-\(dark ? "dark" : "light").png"))
                    }
                }
            }
        }
    }

    private func png(_ image: CGImage) -> Data {
        NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:])!
    }
}
