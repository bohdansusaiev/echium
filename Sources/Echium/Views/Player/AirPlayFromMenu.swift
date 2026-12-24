import AVKit
import SwiftUI

/// AirPlay from a menu item, where it has no button of its own. macOS's list of speakers opens from its own route
/// picker's button alone, so there's one, out of sight behind the menu's, from when AirPlay is chosen until the list
/// closes. Left there it lay over the buttons beside it, and VoiceOver found it, with no name.
@MainActor final class AirPlayFromMenu: NSObject, AVRoutePickerViewDelegate {
    /// Where the list opens from.
    fileprivate(set) weak var anchor: NSView?
    private var picker: AVRoutePickerView?

    /// The list opens, once the menu it was chosen from has gone.
    func open() {
        guard let button = makeButton() else { return devLog("airplay: the picker has no button") }
        DispatchQueue.main.async { button.performClick(nil) }
    }

    /// The picker's own button, in place; nil with no window to be in, or if macOS stops having one.
    func makeButton() -> NSButton? {
        picker?.removeFromSuperview()
        guard let anchor, anchor.window != nil else { return nil }
        let picker = AVRoutePickerView(frame: anchor.bounds)
        picker.delegate = self
        picker.isRoutePickerButtonBordered = false
        for state in [AVRoutePickerView.ButtonState.normal, .normalHighlighted, .active, .activeHighlighted] {
            picker.setRoutePickerButtonColor(.clear, for: state)
        }
        anchor.addSubview(picker)
        self.picker = picker
        return picker.subviews.lazy.compactMap { $0 as? NSButton }.first
    }

    nonisolated func routePickerViewDidEndPresentingRoutes(_ routePickerView: AVRoutePickerView) {
        Task { @MainActor in
            picker?.removeFromSuperview()
            picker = nil
        }
    }
}

/// The empty place the list opens from: behind the button of the menu that has AirPlay in it.
struct AirPlayAnchor: NSViewRepresentable {
    let airPlay: AirPlayFromMenu

    func makeNSView(context: Context) -> NSView {
        let view = NSView()
        airPlay.anchor = view
        return view
    }

    func updateNSView(_ view: NSView, context: Context) { airPlay.anchor = view }
}
