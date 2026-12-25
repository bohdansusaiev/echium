import AppKit
import SwiftUI

/// macOS's pop-up button itself. SwiftUI's menu `Picker` draws the same one, but leaves some 25 KB behind each time a
/// page with it opens (`leaks`, macOS 27): fine in Settings, not on a page that's opened all day.
struct PopUpMenu: NSViewRepresentable {
    let label: String
    let choices: [String]
    /// Which of `choices` shows; none, and it's empty.
    let picked: Int?
    let pick: (Int) -> Void

    func makeCoordinator() -> Coordinator { Coordinator() }

    func makeNSView(context: Context) -> NSPopUpButton {
        let button = NSPopUpButton(frame: .zero, pullsDown: false)
        button.target = context.coordinator
        button.action = #selector(Coordinator.picked)
        button.setAccessibilityLabel(label)
        button.cell?.setAccessibilityLabel(label)   // the cell is what VoiceOver meets
        return button
    }

    func updateNSView(_ button: NSPopUpButton, context: Context) {
        context.coordinator.pick = pick
        if button.itemTitles != choices {
            // One by one: addItems drops a title that's there twice.
            button.removeAllItems()
            for choice in choices { button.menu?.addItem(withTitle: choice, action: nil, keyEquivalent: "") }
        }
        if button.indexOfSelectedItem != picked ?? -1 { button.selectItem(at: picked ?? -1) }
    }

    @MainActor final class Coordinator: NSObject {
        var pick: (Int) -> Void = { _ in }

        @objc func picked(_ button: NSPopUpButton) { pick(button.indexOfSelectedItem) }
    }
}
