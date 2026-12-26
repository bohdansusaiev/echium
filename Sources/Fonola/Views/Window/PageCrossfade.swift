import SwiftUI

extension View {
    /// The window's page fades from one layout into the other as `value` changes. Up Next coming or going changes how
    /// many covers go in a row: at once that's a jump, and moved one by one they pile up on each other. Core
    /// Animation does it, so it costs the app nothing.
    func crossfadesPage(on value: Bool, duration: Double) -> some View {
        background { PageCrossfade(value: value, duration: duration).accessibilityHidden(true) }
    }
}

private struct PageCrossfade: NSViewRepresentable {
    let value: Bool, duration: Double
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeCoordinator() -> Last { Last(value: value) }
    func makeNSView(context: Context) -> NSView { Finder() }

    func updateNSView(_ view: NSView, context: Context) {
        guard context.coordinator.value != value else { return }
        context.coordinator.value = value
        guard !reduceMotion, let layer = Self.page(at: view)?.layer else { return }
        let fade = CATransition()
        fade.type = .fade
        fade.duration = duration
        fade.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
        layer.add(fade, forKey: "layout")
    }

    /// The page's scroll view: the largest there is.
    private static func page(at view: NSView) -> NSView? {
        func scrollViews(in view: NSView) -> [NSView] {
            view is NSScrollView ? [view] : view.subviews.flatMap(scrollViews)
        }
        func area(_ view: NSView) -> CGFloat { view.frame.width * view.frame.height }
        return view.window?.contentView.map(scrollViews)?.max { area($0) < area($1) }
    }

    @MainActor final class Last {
        var value: Bool
        init(value: Bool) { self.value = value }
    }

    private final class Finder: NSView {
        override func hitTest(_ point: NSPoint) -> NSView? { nil }
    }
}
