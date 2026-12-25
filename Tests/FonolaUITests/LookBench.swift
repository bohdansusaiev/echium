import AppKit
import SwiftUI
import Testing
@testable import TestSupport
@testable import Fonola

extension WindowTests {
    @Test(.enabled(if: ProcessInfo.processInfo.environment["LOOK"] != nil)) func lookBench() async throws {
        typealias Cap = @convention(c) (CGRect, UInt32, UInt32, UInt32) -> Unmanaged<CGImage>?
        let cap = unsafeBitCast(dlsym(dlopen(nil, RTLD_NOW), "CGWindowListCreateImage"), to: Cap.self)
        if let size = ProcessInfo.processInfo.environment["SIZE"] {
            UserDefaults.standard.register(defaults: ["NSTableViewDefaultSizeMode": Int(size)!])
        }
        let dir = ProcessInfo.processInfo.environment["LOOK"]!
        try await TestWindow.with(Self.small, scrollBars: .overlay) { fonola in
            let w = fonola.window, number = UInt32(w.windowNumber)
            w.styleMask = [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView]
            w.titlebarAppearsTransparent = true
            w.level = NSWindow.Level(Int(CGWindowLevelForKey(.desktopIconWindow)) + 1)
            w.ignoresMouseEvents = true
            w.setFrame(NSRect(x: 100, y: 100, width: 1200, height: 760), display: true)
            w.orderBack(nil)
            @MainActor func shot(_ name: String) async throws {
                try await fonola.settle(); try await Task.sleep(for: .milliseconds(700))
                guard let image = cap(.null, 8, number, 1)?.takeRetainedValue() else { print("LK none"); return }
                try NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:])!
                    .write(to: URL(filePath: "\(dir)/\(name).png"))
                print("LK", name, image.width, image.height)
            }
            if ProcessInfo.processInfo.environment["VIOLET"] != nil {
                UserDefaults.standard.set("system", forKey: "accent")   // ACCENT
                UserDefaults.standard.set(ProcessInfo.processInfo.environment["STYLE"] ?? "toolbar", forKey: "playerStyle")
                for name in ["isKeyWindow", "isMainWindow", "hasKeyAppearance", "hasMainAppearance", "_hasActiveAppearance"] {
                    if let m = class_getInstanceMethod(NSWindow.self, NSSelectorFromString(name)) {
                        let yes: @convention(block) (AnyObject) -> Bool = { _ in true }
                        method_setImplementation(m, imp_implementationWithBlock(yes))
                    }
                }
                NotificationCenter.default.post(name: NSWindow.didBecomeKeyNotification, object: w)
                NotificationCenter.default.post(name: NSWindow.didBecomeMainNotification, object: w)
                for (mode, look) in [("light", NSAppearance.Name.aqua), ("dark", .darkAqua)] {
                    w.appearance = NSAppearance(named: look)
                    try await fonola.open("liked"); if mode == "light" { try await fonola.press("Song 5", on: "liked") }
                    try await fonola.ask(["upNext": true]); try await shot("\(mode)-liked")
                    try await fonola.ask(["upNext": false, "page": "UC1"]); try await shot("\(mode)-artist")
                }
                return
            }
            if ProcessInfo.processInfo.environment["HEROES"] != nil {
                looksActive()
                let banner = NSImage(size: NSSize(width: 1000, height: 420), flipped: false) { rect in
                    NSGradient(colors: [.systemTeal, .systemPurple, .systemOrange, .systemPink])?.draw(in: rect, angle: -20)
                    return true
                }.cgImage(forProposedRect: nil, context: nil, hints: nil)!
                FakeYouTube.covers.withLock { $0["any"] = NSBitmapImageRep(cgImage: banner).representation(using: .png, properties: [:])! }
                for (mode, look) in [("light", NSAppearance.Name.aqua), ("dark", .darkAqua)] {
                    w.appearance = NSAppearance(named: look)
                    try await fonola.open("UCchannel"); try await shot("\(mode)-channel")
                    try await fonola.open("UC1"); try await shot("\(mode)-artist")
                    try await fonola.ask(["upNext": true]); try await shot("\(mode)-artist-next")
                    try await fonola.ask(["upNext": false])
                    let clip = fonola.page!.contentView
                    clip.scroll(to: NSPoint(x: clip.bounds.minX, y: clip.bounds.minY - 90)); try await shot("\(mode)-pulled")
                    clip.scroll(to: NSPoint(x: clip.bounds.minX, y: 140)); try await shot("\(mode)-scrolled")
                    try await fonola.open("explore"); try await shot("\(mode)-explore")
                    try await fonola.open("search"); try await shot("\(mode)-search")
                }
                return
            }
            if ProcessInfo.processInfo.environment["PODCASTS"] != nil {
                for (mode, look) in [("light", NSAppearance.Name.aqua), ("dark", .darkAqua)] {
                    w.appearance = NSAppearance(named: look)
                    try await fonola.open("podcasts")
                    if mode == "light" { try await fonola.press("The clock that lied") }
                    try await shot("\(mode)-podcasts")
                    try await fonola.open("MPSPPLnight"); try await shot("\(mode)-show")
                }
                return
            }
            if ProcessInfo.processInfo.environment["OWN"] != nil {
                w.appearance = NSAppearance(named: .darkAqua)
                try await fonola.open("VLOWN"); try await shot("wide")
                w.setFrame(NSRect(x: 100, y: 100, width: 985, height: 650), display: true); try await shot("narrow")
                try await fonola.open("playlists"); FakeYouTube.hold("browse VLOWN"); try await fonola.open("VLOWN"); try await shot("reading")
                FakeYouTube.hold(nil)
                return
            }
            if ProcessInfo.processInfo.environment["ROWS"] != nil {
                try await fonola.open("liked"); try await shot("liked")
                try await fonola.open("MPREb_1"); try await shot("album")
                try await fonola.ask(["upNext": true, "page": "liked"])
                w.setFrame(NSRect(x: 100, y: 100, width: 880, height: 600), display: true); try await shot("tight")
                return
            }
            try await fonola.open("home"); try await shot("home")
            if ProcessInfo.processInfo.environment["SIZE"] != nil { return }
            try await fonola.ask(["upNext": true]); try await shot("upnext")
            w.appearance = NSAppearance(named: .darkAqua); try await shot("dark")
            UserDefaults.standard.set(false, forKey: "liquidGlass"); try await shot("solid")
            UserDefaults.standard.set(true, forKey: "liquidGlass"); w.appearance = nil
            w.setFrame(NSRect(x: 100, y: 100, width: 880, height: 600), display: true); try await shot("narrow")
        }
    }
}
