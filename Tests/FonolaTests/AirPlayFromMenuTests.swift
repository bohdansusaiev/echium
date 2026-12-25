import AppKit
import SwiftUI
import Testing
@testable import Fonola

@MainActor struct AirPlayFromMenuTests {
    /// The menu's AirPlay… presses the system picker's own button: without one, choosing it would do nothing.
    @Test func thePickerHasAButtonToPress() {
        let airPlay = AirPlayFromMenu()
        #expect(airPlay.makeButton() == nil, "no window yet")
        let host = NSHostingView(rootView: AirPlayAnchor(airPlay: airPlay).frame(width: 26, height: 26))
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 60, height: 60), styleMask: [.borderless],
                              backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.contentView = host
        host.layoutSubtreeIfNeeded()
        #expect(airPlay.makeButton()?.isEnabled == true)
        _ = airPlay.makeButton()
        #expect(airPlay.anchor?.subviews.count == 1, "one at a time")
    }
}
