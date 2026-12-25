import AppKit
import SwiftUI
import Testing
@testable import TestSupport
@testable import Echium

extension WindowTests {
    private static var busy: FakeYouTube.Library {
        var l = small
        l.moreHome = 12
        l.liked = (1...200).map { .init(id: "s\($0)", title: "Liked \($0)", artist: "Artist", album: "Album", length: "3:21") }
        return l
    }

    @Test(.enabled(if: ProcessInfo.processInfo.environment["SWITCH"] != nil)) func switchBench() async throws {
        typealias Cap = @convention(c) (CGRect, UInt32, UInt32, UInt32) -> Unmanaged<CGImage>?
        let cap = unsafeBitCast(dlsym(dlopen(nil, RTLD_NOW), "CGWindowListCreateImage"), to: Cap.self)
        let dir = ProcessInfo.processInfo.environment["SWITCH"]!
        try await TestWindow.with(Self.busy, scrollBars: .overlay, animates: true) { echium in
            let w = echium.window, number = UInt32(w.windowNumber)
            w.styleMask = [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView]
            w.titlebarAppearsTransparent = true
            w.level = NSWindow.Level(Int(CGWindowLevelForKey(.desktopIconWindow)) + 1)
            w.ignoresMouseEvents = true
            w.setFrame(NSRect(x: 100, y: 100, width: 1200, height: 760), display: true)
            w.orderBack(nil)
            for (tag, from, to, scrolled, quick) in [
                ("scrolled", "home", "VLPL1", 0.4, false), ("scrolled2", "home", "VLPL1", 0.4, false),
                ("quick", "home", "VLPL1", 0, true), ("quick2", "liked", "home", 0, true),
                ("album", "home", "MPREb_1", 0.3, false), ("liked", "home", "liked", 0.4, false)] {
                if quick {
                    try await echium.open("albums"); try await Task.sleep(for: .milliseconds(700))
                    NotificationCenter.default.post(name: .devUI, object: nil, userInfo: ["page": from])
                    try await Task.sleep(for: .milliseconds(180))
                } else {
                    try await echium.open(from); try await Task.sleep(for: .milliseconds(700))
                    if let page = echium.page { try await echium.scroll(page, to: scrolled) }
                    try await Task.sleep(for: .milliseconds(200))
                }
                let start = Date.now
                NotificationCenter.default.post(name: .devUI, object: nil, userInfo: ["page": to])
                var shots: [(Int, CGImage)] = []
                while Date.now.timeIntervalSince(start) < 0.7 {
                    if let i = cap(.null, 8, number, 16)?.takeRetainedValue() {   // nominal resolution
                        shots.append((Int(Date.now.timeIntervalSince(start) * 1000), i))
                    }
                    try await Task.sleep(for: .milliseconds(12))
                }
                for (ms, i) in shots {
                    try NSBitmapImageRep(cgImage: i).representation(using: .png, properties: [:])!
                        .write(to: URL(filePath: "\(dir)/\(tag)-\(String(format: "%03d", ms)).png"))
                }
                print("SW", tag, shots.count, shots.map(\.0))
            }
        }
    }
}
