import SwiftUI
import YTMKit

/// Home's search field: an AppKit text field, for AppKit's own suggestions menu under it
/// (`NSTextSuggestionsDelegate`). Recent searches, local matches and YouTube Music hits
/// with their pictures; for a pasted YouTube link, what it is and what it
/// offers. ↑↓ choose; Return runs the row chosen or, with none, searches for what's typed (plays or
/// opens a link); Escape closes the menu, then empties the field. SwiftUI's `textInputSuggestions`
/// only fills in text, so an artist couldn't open its page from it.
struct SearchField: NSViewRepresentable {
    @Binding var text: String
    /// Changed to put the cursor in the field (⌘F).
    let focusRequest: Int
    /// Changed to empty the field, the cursor in it (its ⓧ).
    let clearRequest: Int
    /// Changed to take the cursor out of it.
    let leaveRequest: Int
    var searchContext = SearchContext()
    var subscribed = Set<String>()
    var localHits: @MainActor (String) async -> [MusicHit] = { _ in [] }
    /// Full results for `text`.
    let search: () -> Void
    /// A top hit chosen: a song plays, an artist or album opens.
    let open: (ShelfItem) -> Void
    /// A pasted link's row chosen, or Return on a link: what it does.
    let link: (LinkTarget, LinkAction) -> Void
    /// The account's recent searches, for the menu's Recent.
    let recent: RecentSearches
    /// Whether the cursor is in the field.
    let cursor: (Bool) -> Void
    /// A key pressed in it (↑, ↓, Return, Escape): true when the list of recent searches took it.
    let key: (Selector) -> Bool

    func makeCoordinator() -> SearchSuggester { SearchSuggester() }

    func makeNSView(context: Context) -> NSTextField {
        let field = CursorField(string: text)
        field.cursor = { [weak coordinator = context.coordinator] in coordinator?.parent?.cursor($0) }
        field.isBezeled = false
        field.drawsBackground = false
        field.focusRingType = .none
        field.placeholderString = searchContext.placeholder
        field.setAccessibilityLabel(String(localized: "Search"))
        field.delegate = context.coordinator
        field.suggestionsDelegate = context.coordinator
        field.target = context.coordinator
        field.action = #selector(SearchSuggester.submit)
        // Return searches; a click elsewhere only leaves the field. Sent then too, an emptied field searched for
        // nothing, which YouTube Music refuses (HTTP 400).
        field.cell?.sendsActionOnEndEditing = false
        context.coordinator.focusRequest = focusRequest
        context.coordinator.clearRequest = clearRequest
        context.coordinator.leaveRequest = leaveRequest
        context.coordinator.lastText = text
        return field
    }

    func updateNSView(_ field: NSTextField, context: Context) {
        context.coordinator.parent = self
        if field.placeholderString != searchContext.placeholder { field.placeholderString = searchContext.placeholder }
        // While it's being edited the field has the last word, as it shows a highlighted row's text, unless the words
        // were changed elsewhere: a recent search chosen, or Home's row.
        if field.stringValue != text, field.currentEditor() == nil || context.coordinator.lastText != text {
            field.stringValue = text
        }
        context.coordinator.lastText = text
        if context.coordinator.focusRequest != focusRequest {
            context.coordinator.focusRequest = focusRequest
            if let window = field.window {
                window.makeFirstResponder(field)
            } else {
                Task { @MainActor in field.window?.makeFirstResponder(field) }
            }
        }
        if context.coordinator.clearRequest != clearRequest {
            context.coordinator.clearRequest = clearRequest
            context.coordinator.clear(field)
            field.window?.makeFirstResponder(field)
        }
        if context.coordinator.leaveRequest != leaveRequest {
            context.coordinator.leaveRequest = leaveRequest
            if field.currentEditor() != nil { field.window?.makeFirstResponder(nil) }
        }
    }

    func sizeThatFits(_ proposal: ProposedViewSize, nsView field: NSTextField, context: Context) -> CGSize? {
        CGSize(width: proposal.width ?? 100, height: field.intrinsicContentSize.height)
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
