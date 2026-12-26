import SwiftUI

/// The search field's text: an AppKit one, so that ↑, ↓, Return and Escape reach the list under it
/// (`SearchablePage.key`) and a click anywhere in the capsule can put the cursor in it.
struct SearchField: NSViewRepresentable {
    /// How far in from its left edge an AppKit text field draws its text. SwiftUI places it that much further out, so
    /// that the text is where the view starts.
    static let textInset: CGFloat = 2

    @Binding var text: String
    let placeholder: String
    /// Changed to put the cursor in the field (⌘F).
    let focusRequest: Int
    /// Changed to empty the field, the cursor in it (its ×).
    let clearRequest: Int
    /// Changed to take the cursor out of it.
    let leaveRequest: Int
    /// Words typed by hand, at each letter.
    let typed: (String) -> Void
    /// Return, when `key` didn't take it.
    let submit: () -> Void
    /// Whether the cursor is in the field.
    let cursor: (Bool) -> Void
    /// A key pressed in it: true when it's been dealt with.
    let key: (Selector) -> Bool

    func makeCoordinator() -> Editor { Editor() }

    func makeNSView(context: Context) -> NSTextField {
        let field = CursorField(string: text)
        field.cursor = { [weak editor = context.coordinator] in editor?.parent?.cursor($0) }
        field.isBezeled = false
        field.drawsBackground = false
        field.focusRingType = .none
        field.placeholderString = placeholder
        field.setAccessibilityLabel(String(localized: "Search"))
        field.delegate = context.coordinator
        field.target = context.coordinator
        field.action = #selector(Editor.submit)
        // Return searches; a click elsewhere only leaves the field. Sent then too, an emptied field searched for
        // nothing, which YouTube Music refuses (HTTP 400).
        field.cell?.sendsActionOnEndEditing = false
        context.coordinator.focusRequest = focusRequest
        context.coordinator.clearRequest = clearRequest
        context.coordinator.leaveRequest = leaveRequest
        return field
    }

    func updateNSView(_ field: NSTextField, context: Context) {
        let editor = context.coordinator
        editor.parent = self
        if field.placeholderString != placeholder { field.placeholderString = placeholder }
        if field.stringValue != text { field.stringValue = text }
        if editor.focusRequest != focusRequest {
            editor.focusRequest = focusRequest
            if let window = field.window {
                window.makeFirstResponder(field)
            } else {
                Task { @MainActor in field.window?.makeFirstResponder(field) }
            }
        }
        if editor.clearRequest != clearRequest {
            editor.clearRequest = clearRequest
            editor.clear(field)
            field.window?.makeFirstResponder(field)
        }
        if editor.leaveRequest != leaveRequest {
            editor.leaveRequest = leaveRequest
            if field.currentEditor() != nil { field.window?.makeFirstResponder(nil) }
        }
    }

    func sizeThatFits(_ proposal: ProposedViewSize, nsView field: NSTextField, context: Context) -> CGSize? {
        CGSize(width: proposal.width ?? 100, height: field.intrinsicContentSize.height)
    }

    /// Keeps the text in step, and passes the keys on.
    @MainActor final class Editor: NSObject, NSTextFieldDelegate {
        var parent: SearchField?
        var focusRequest = 0, clearRequest = 0, leaveRequest = 0

        func controlTextDidChange(_ note: Notification) {
            guard let field = note.object as? NSTextField else { return }
            parent?.text = field.stringValue
            parent?.typed(field.stringValue)
        }

        @objc func submit(_ field: NSTextField) { parent?.submit() }

        func clear(_ field: NSTextField) {
            field.stringValue = ""
            parent?.text = ""
        }

        func control(_ control: NSControl, textView: NSTextView, doCommandBy selector: Selector) -> Bool {
            parent?.key(selector) ?? false
        }
    }
}

/// Says when the cursor comes and goes: AppKit's own notifications wait for something to be typed.
private final class CursorField: NSTextField {
    var cursor: (Bool) -> Void = { _ in }

    override func becomeFirstResponder() -> Bool {
        defer { tell() }
        return super.becomeFirstResponder()
    }

    override func textDidEndEditing(_ note: Notification) {
        super.textDidEndEditing(note)
        tell()
    }

    /// A moment later: SwiftUI may be updating its views now, and after Return the cursor is back in the field.
    private func tell() {
        Task { cursor(currentEditor() != nil) }
    }
}
