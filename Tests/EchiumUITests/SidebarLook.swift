import AppKit
import SwiftUI
import Testing
@testable import TestSupport
@testable import Echium

extension WindowTests {
    /// Pictures of Settings › Appearance and of the sidebar with Podcasts and Albums hidden, for a look:
    /// `SIDEBAR=<folder> swift test --filter sidebarLook`.
    @Test(.enabled(if: ProcessInfo.processInfo.environment["SIDEBAR"] != nil)) func sidebarLook() async throws {
        typealias Capture = @convention(c) (CGRect, UInt32, UInt32, UInt32) -> Unmanaged<CGImage>?
        let capture = unsafeBitCast(dlsym(dlopen(nil, RTLD_NOW), "CGWindowListCreateImage"), to: Capture.self)
        let folder = ProcessInfo.processInfo.environment["SIDEBAR"]!
        for name in ["isKeyWindow", "isMainWindow", "hasKeyAppearance", "hasMainAppearance", "_hasActiveAppearance"] {
            if let method = class_getInstanceMethod(NSWindow.self, NSSelectorFromString(name)) {
                let yes: @convention(block) (AnyObject) -> Bool = { _ in true }
                method_setImplementation(method, imp_implementationWithBlock(yes))
            }
        }
        @MainActor func shoot(_ window: NSWindow, _ echium: TestWindow, _ name: String) async throws {
            window.level = NSWindow.Level(Int(CGWindowLevelForKey(.desktopIconWindow)) + 1)
            window.ignoresMouseEvents = true
            window.orderBack(nil)
            NotificationCenter.default.post(name: NSWindow.didBecomeKeyNotification, object: window)
            for dark in [false, true] {
                window.appearance = NSAppearance(named: dark ? .darkAqua : .aqua)
                try await echium.settle()
                try await Task.sleep(for: .milliseconds(700))
                let image = try #require(capture(.null, 8, UInt32(window.windowNumber), 1)?.takeRetainedValue())
                try NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:])!
                    .write(to: URL(filePath: "\(folder)/\(name)-\(dark ? "dark" : "light").png"))
            }
        }
        for signedIn in [true, false] {
            try await TestWindow.with(Self.small, scrollBars: .overlay, signedIn: signedIn) { echium in
                let window = echium.window
                window.styleMask = [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView]
                window.titlebarAppearsTransparent = true
                window.setFrame(NSRect(x: 100, y: 100, width: 1200, height: 760), display: true)
                if !signedIn {
                    try await echium.hasDownloaded(["Song 1", "Song 2"])
                    try await echium.open("downloads")
                    return try await shoot(window, echium, "signed-out")
                }
                UserDefaults.standard.set("podcasts,albums", forKey: HiddenSidebarEntries.key)
                try await echium.open("songs")
                try await shoot(window, echium, "sidebar")
                window.orderOut(nil)
                for height in [600, 980] {   // as it opens, and all of it
                    let settings = NSWindow(contentRect: NSRect(x: 100, y: 60, width: 620, height: height),
                                            styleMask: [.titled, .closable], backing: .buffered, defer: false)
                    settings.isReleasedWhenClosed = false
                    settings.title = "Appearance"
                    settings.contentView = NSHostingView(rootView: AppearancePane().tint(AccentChoice.standard.tint))
                    try await shoot(settings, echium, height == 600 ? "settings" : "settings-whole")
                    settings.close()
                }
            }
        }
    }
}
