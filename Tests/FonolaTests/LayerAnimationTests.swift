import AppKit
import SwiftUI
import Testing
@testable import Fonola

/// What moves for as long as music plays is moved by macOS, not drawn by Fonola frame after frame.
@MainActor struct LayerAnimationTests {
    /// The bars themselves: `EqualizerBars` keeps them still with Reduce Motion, which GitHub's Macs have on.
    @Test func theBarsBounceOnlyWhileItPlays() throws {
        func bars(_ isMoving: Bool) -> BouncingBars { BouncingBars(isMoving: isMoving, color: .black) }
        let (window, host) = shown(bars(true))
        defer { window.close() }
        #expect(animations(host.layer).sorted() == ["bounce", "bounce", "bounce"])
        host.rootView = bars(false)
        settle(host)
        #expect(animations(host.layer) == [])
        host.rootView = bars(true)
        settle(host)
        #expect(animations(host.layer).count == 3)
        let (view, parent) = (host, try #require(window.contentView?.superview))
        view.removeFromSuperview()   // as a row scrolled away
        parent.addSubview(view)
        settle(view)
        #expect(animations(host.layer).count == 3, "they stand still once they've been out of the window")
    }

    @Test func theArtworkDriftsUnlessItsToStandStill() throws {
        let cover = try #require(CGContext(data: nil, width: 300, height: 300, bitsPerComponent: 8, bytesPerRow: 0,
                                           space: CGColorSpaceCreateDeviceRGB(),
                                           bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)?.makeImage())
        let (window, host) = shown(DriftingPicture(cover: cover, isStill: false))
        defer { window.close() }
        #expect(animations(host.layer).sorted() == ["position.x", "position.y", "transform.rotation.z", "transform.scale"])
        #expect(pictures(host.layer) == 1)
        host.rootView = DriftingPicture(cover: cover, isStill: true)
        settle(host)
        #expect(animations(host.layer) == [])
        #expect(pictures(host.layer) == 1, "still, it's there all the same")
        host.rootView = DriftingPicture(cover: nil, isStill: true)
        settle(host)
        #expect(pictures(host.layer) == 0, "the last song's cover stays on one without")
    }

    private func shown<Content: View>(_ view: Content) -> (NSWindow, NSHostingView<Content>) {
        let window = NSWindow(contentRect: CGRect(x: 0, y: 0, width: 400, height: 300), styleMask: .borderless,
                              backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        let host = NSHostingView(rootView: view)
        window.contentView = host
        settle(host)
        return (window, host)
    }

    private func settle(_ view: NSView) {
        for _ in 0..<3 {
            view.layoutSubtreeIfNeeded()
            RunLoop.main.run(until: .now + 0.02)
        }
    }

    /// The names of the endless animations in the tree.
    private func animations(_ layer: CALayer?) -> [String] {
        guard let layer else { return [] }
        let own = (layer.animationKeys() ?? []).filter { layer.animation(forKey: $0)?.repeatCount == .infinity }
        return own + (layer.sublayers ?? []).flatMap(animations)
    }

    /// Layers with a picture blown up to fill the view.
    private func pictures(_ layer: CALayer?) -> Int {
        guard let layer else { return 0 }
        let own = layer.contents != nil && layer.transform.m11 > 1 ? 1 : 0
        return own + (layer.sublayers ?? []).map(pictures).reduce(0, +)
    }
}
