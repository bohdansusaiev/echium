import AppKit
import SwiftUI
import Testing
import WebKit
@testable import Echium

extension WindowTests {
    /// Pictures of the sign-in sheet over a page, for a look: `SIGNIN=<folder> swift test --filter signInLook`.
    @Test(.enabled(if: ProcessInfo.processInfo.environment["SIGNIN"] != nil)) func signInLook() async throws {
        typealias Capture = @convention(c) (CGRect, CFArray, UInt32) -> Unmanaged<CGImage>?
        let capture = unsafeBitCast(dlsym(dlopen(nil, RTLD_NOW), "CGWindowListCreateImageFromArray"), to: Capture.self)
        let folder = ProcessInfo.processInfo.environment["SIGNIN"]!
        let images = URL(filePath: #filePath).deletingLastPathComponent().appending(path: "../../docs/images")
        NSApplication.shared.applicationIconImage = NSImage(contentsOf: images.appending(path: "icon.png"))
        for name in ["isKeyWindow", "isMainWindow", "hasKeyAppearance", "hasMainAppearance", "_hasActiveAppearance"] {
            if let method = class_getInstanceMethod(NSWindow.self, NSSelectorFromString(name)) {
                let yes: @convention(block) (AnyObject) -> Bool = { _ in true }
                method_setImplementation(method, imp_implementationWithBlock(yes))
            }
        }
        let steps = ProcessInfo.processInfo.environment["STEPS"]?.split(separator: ",").compactMap {
            SignInStep(rawValue: String($0))
        } ?? SignInStep.allCases.filter { $0 != .google }
        for dark in [false, true] {
            for step in steps {
                let page = NSImage(contentsOf: images.appending(path: "\(dark ? "dark" : "light")-album.png"))!
                let window = NSWindow(contentRect: NSRect(x: 80, y: 80, width: 1200, height: 750),
                                      styleMask: [.borderless], backing: .buffered, defer: false)
                window.isReleasedWhenClosed = false
                window.animationBehavior = .none
                window.ignoresMouseEvents = true
                window.level = NSWindow.Level(Int(CGWindowLevelForKey(.desktopIconWindow)) + 1)
                window.appearance = NSAppearance(named: dark ? .darkAqua : .aqua)
                window.contentView = NSHostingView(rootView: Image(nsImage: page).resizable()
                    .frame(width: 1200, height: 750)
                    .sheet(item: .constant(step)) { SignInSheet($0) }
                    .environment(Account())
                    .tint(AccentChoice.standard.tint))
                window.orderBack(nil)
                try await Task.sleep(for: .milliseconds(1500))
                let sheet = try #require(window.attachedSheet ?? window.childWindows?.first)
                if step == .google {   // WebKit draws nothing in a window that others cover, unless told to
                    func webs(_ view: NSView) -> [WKWebView] {
                        [view as? WKWebView].compactMap(\.self) + view.subviews.flatMap(webs)
                    }
                    let web = try #require(webs(sheet.contentView!).first)
                    web.perform(NSSelectorFromString("_setWindowOcclusionDetectionEnabled:"), with: nil)
                    try await Task.sleep(for: .seconds(4))
                }
                print("LK", step, dark, sheet.frame, sheet.isOpaque, sheet.hasShadow)
                let ids = [sheet, window].map { UnsafeRawPointer(bitPattern: $0.windowNumber) }
                let list = ids.withUnsafeBufferPointer {
                    CFArrayCreate(nil, UnsafeMutablePointer(mutating: $0.baseAddress), $0.count, nil)!
                }
                let image = try #require(capture(.null, list, 0)?.takeRetainedValue())
                try NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:])!
                    .write(to: URL(filePath: "\(folder)/\(dark ? "black" : "white")-\(step.rawValue).png"))
                window.endSheet(sheet)
                window.close()
            }
        }
    }
}
