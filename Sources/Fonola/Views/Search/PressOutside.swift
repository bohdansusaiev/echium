import SwiftUI

/// Says when the mouse is pressed anywhere else in the window: in the sidebar, the title bar, the player. The press
/// goes on to what's there.
struct PressOutside: NSViewRepresentable {
    let isOn: Bool
    let press: () -> Void

    func makeNSView(context: Context) -> WatchView { WatchView() }

    func updateNSView(_ view: WatchView, context: Context) {
        view.press = press
        view.isOn = isOn
    }

    static func dismantleNSView(_ view: WatchView, coordinator: ()) { view.isOn = false }

    final class WatchView: NSView {
        var press: () -> Void = {}
        private var monitor: Any?
        var isOn = false {
            didSet {
                guard isOn != oldValue else { return }
                if let monitor { NSEvent.removeMonitor(monitor) }
                monitor = nil
                guard isOn else { return }
                let presses: NSEvent.EventTypeMask = [.leftMouseDown, .rightMouseDown]
                monitor = NSEvent.addLocalMonitorForEvents(matching: presses) { [weak self] in
                    self?.look(at: $0)
                    return $0
                }
            }
        }

        func look(at event: NSEvent) {
            guard isOn, event.window === window,
                  !bounds.contains(convert(event.locationInWindow, from: nil)) else { return }
            // Once the press has done its own: another text field may have the cursor by then.
            Task { press() }
        }

        override func hitTest(_ point: NSPoint) -> NSView? { nil }
    }
}
