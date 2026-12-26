import SwiftUI
import YTMKit

/// A page with the search field always at its top: Home and Explore. The field grows into the recent searches while
/// it's empty, and into what's found while words are typed (`SearchPanel`).
struct SearchablePage<Content: View>: View {
    @Binding var query: String
    /// What the results under the field are for; nil on the page itself.
    var submitted: String?
    @Binding var context: SearchContext
    /// Changed to put the cursor in the field.
    let focusRequest: Int
    let search: () -> Void
    /// Back to the page itself from the results.
    var close: () -> Void = {}
    /// The cursor leaves the field, for the page.
    let leaveField: () -> Void
    @ViewBuilder let content: Content
    @State private var menu = SearchMenu()
    @State private var clearRequest = 0
    @State private var leaveRequest = 0
    /// A click on the capsule around the text puts the cursor in it too.
    @State private var clicks = 0
    @State private var hasCursor = false
    /// The field was empty at the last letter.
    @State private var wasEmpty = true
    /// The row ↑ and ↓ have reached.
    @State private var picked: String?
    @State private var fieldTop: CGFloat = 0
    @State private var pageBottom: CGFloat = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.isFullScreen) private var isFullScreen
    @Environment(Account.self) private var account
    @Environment(Downloads.self) private var downloads
    @Environment(Player.self) private var player
    @Environment(\.page) private var page
    @Environment(\.pageMargins) private var margins
    @Environment(\.pageTop) private var pageTop

    /// Recent searches shown; more are kept.
    static var recentShown: Int { 5 }

    /// What the panel shows: nothing, and it's shut.
    private var sections: [SearchMenu.Section] {
        guard hasCursor else { return [] }
        return query.isEmpty ? recent : menu.sections
    }

    private var recent: [SearchMenu.Section] {
        let recent = account.searches.all.prefix(Self.recentShown).map(SearchMenu.Row.recent)
        return recent.isEmpty ? [] : [.init(title: String(localized: "Recent"), rows: recent)]
    }

    var body: some View {
        let sections = sections
        content
            // Over the page, under the panel. A click beside it only closes it, as with a menu.
            .overlay { if !sections.isEmpty { PressArea(press: leave).accessibilityHidden(true) } }
            .topBar(spacing: 12, fades: true) {
                VStack(alignment: .leading, spacing: 10) {
                    field(sections)
                        .background { titleBar }
                        .onGeometryChange(for: CGFloat.self) { $0.frame(in: .global).minY } action: { fieldTop = $0 }
                        .zIndex(1)
                    // ⌘F on Albums or Liked Songs looks there first, and says so. The results have their own.
                    if submitted == nil, context.scope != .everywhere {
                        SearchScopePicker(context: $context).frame(maxWidth: .infinity, alignment: .trailing)
                    }
                }
                .padding(.horizontal, 4)
                .padding(margins)
                .animation(reduceMotion ? nil : .smooth(duration: 0.4), value: margins.trailing)   // with Up Next
                .padding(.top, isFullScreen ? 16 : WindowChrome.pageTop < pageTop ? 0 : Self.lift)
            }
            .onGeometryChange(for: CGFloat.self) { $0.frame(in: .global).maxY } action: { pageBottom = $0 }
            .onChange(of: sections.flatMap(\.rows).map(\.id)) { _, ids in
                if let picked, !ids.contains(picked) { self.picked = nil }
            }
            .onChange(of: hasCursor) { if !hasCursor { menu.close() } }
            .onChange(of: context) { if !menu.sections.isEmpty { look(for: query) } }
    }

    /// Up beside the window's buttons, on their line, where there's a sidebar for them to be on. In full screen it's
    /// clear of the menu bar and those buttons, which came down over it and took its clicks.
    private static var lift: CGFloat { WindowChrome.buttonsLine - SearchPanel.fieldHeight / 2 - WindowChrome.pageTop }

    /// Above the field and beside it, the window's title bar: a drag there moves the window.
    private var titleBar: some View {
        Color.clear.titleBarArea()
            .padding(.top, SearchPanel.fieldHeight / 2 - WindowChrome.buttonsLine)
            .padding(.leading, -margins.leading - 4)
            .padding(.trailing, -margins.trailing - 4)
    }

    // MARK: The field

    private func field(_ sections: [SearchMenu.Section]) -> some View {
        HStack(spacing: 0) {
            Image(systemName: "magnifyingglass").foregroundStyle(.secondary).accessibilityHidden(true)
                .allowsHitTesting(false)
                .frame(width: SearchPanel.picture)
                .padding(.trailing, SearchPanel.gap)
            SearchField(text: $query, placeholder: context.placeholder, focusRequest: focusRequest + clicks,
                        clearRequest: clearRequest, leaveRequest: leaveRequest, typed: look, submit: submit,
                        cursor: { hasCursor = $0 }, key: key)
            if query.isEmpty {
                Text("⌘F").font(.subheadline).foregroundStyle(.secondary).accessibilityHidden(true)
                    .allowsHitTesting(false)
                    .padding(.trailing, SearchPanel.inset)
            } else {   // as in any macOS search field
                Button("Clear Search", systemImage: "xmark", action: clear)
                    .labelStyle(.iconOnly)
                    .font(.system(size: 10, weight: .semibold))
                    .buttonStyle(GlyphButtonStyle(size: SearchPanel.removeSize))
                    .foregroundStyle(.secondary)
                    .padding(.trailing, SearchPanel.removeInset)
            }
        }
        .padding(.leading, SearchPanel.inset)
        .frame(height: SearchPanel.fieldHeight)
        .background { PressArea(cursor: .iBeam) { clicks += 1 } }   // the text alone is half as high as the capsule
        .background(alignment: .top) {
            SearchPanel(sections: sections, isWaiting: menu.isWaiting,
                        typed: query.trimmingCharacters(in: .whitespaces), picked: picked,
                        maxHeight: pageBottom - fieldTop - 12, choose: choose,
                        remove: { search in withMotion(.smooth(duration: 0.25)) { remove(search) } },
                        removeAll: { withMotion(.smooth(duration: 0.25)) { account.searches.removeAll() } })
                .background { PressOutside(isOn: hasCursor) { if hasCursor { leave() } } }
        }
    }

    private func remove(_ search: RecentSearch) {
        account.searches.remove(search)
        if !query.isEmpty { look(for: query) }
    }

    private func look(for typed: String) {
        if wasEmpty, !typed.isEmpty { menu.keep(recent) }
        wasEmpty = typed.isEmpty
        menu.look(for: typed, in: context, recent: account.searches.matching(typed),
                  subscribed: account.library.subscribedIDs) { [context] typed in
            await MusicQuery.Input(query: MusicQuery(typed, context: context), library: account.library.searchable,
                                   downloads: downloads.index, liked: account.liked ?? [],
                                   history: account.library.history ?? []).hits()
        }
    }

    /// Return with no row chosen. A link does what its first row does; one that won't play is searched for.
    private func submit() {
        let text = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let link = YouTubeLink(text) else { return search(for: text) }
        if let last = menu.lastLink, last.text == text, let first = last.target.actions.first {
            return follow(last.target, first)
        }
        Task {
            if let target = try? await ytm.open(link), let first = target.actions.first {
                follow(target, first)
            } else {
                search(for: text)
            }
        }
    }

    /// Full results for `text`, which goes into Recent unless it's a link.
    private func search(for text: String) {
        guard !text.isEmpty else { return }
        if YouTubeLink(text) == nil { account.searches.add(text) }
        menu.close()
        query = text
        search()
    }

    private func choose(_ row: SearchMenu.Row) {
        switch row {
        case .recent(.words(let words)), .search(let words, _), .failure(_, let words): search(for: words)
        case .recent(.item(let item)), .hit(let item, _, _):
            account.searches.add(.item(item))
            leave()
            open(item)
        case .link(let target, let action): follow(target, action)
        case .readingLink: break
        }
    }

    /// A song plays, an artist or album opens.
    private func open(_ item: ShelfItem) {
        if let track = item.track {
            TrackActions.play([track], from: track, on: player)
        } else if let target = item.page {
            page?.wrappedValue = target
        }
    }

    /// A link plays or opens, and leaves the field empty: its address has done its job.
    private func follow(_ target: LinkTarget, _ action: LinkAction) {
        menu.close()
        (query, wasEmpty) = ("", true)
        leave()
        target.perform(action, on: player) { page?.wrappedValue = $0 }
    }

    private func leave() {
        leaveRequest += 1
        leaveField()
    }

    /// The cursor stays in it, over the recent searches.
    private func clear() {
        wasEmpty = true
        menu.close()
        clearRequest += 1
        if submitted != nil { close() }
    }

    /// ↑ and ↓ go through the rows, Return opens the one reached. Escape closes the list, then empties the field, then
    /// leaves it.
    private func key(_ selector: Selector) -> Bool {
        let rows = sections.flatMap(\.rows), index = rows.firstIndex { $0.id == picked }
        switch selector {
        case #selector(NSResponder.moveDown(_:)) where !rows.isEmpty: pick(rows[min((index ?? -1) + 1, rows.count - 1)])
        case #selector(NSResponder.moveUp(_:)) where !rows.isEmpty: pick(index.flatMap { $0 > 0 ? rows[$0 - 1] : nil })
        case #selector(NSResponder.insertNewline(_:)):
            guard let index else { return false }
            choose(rows[index])
        case #selector(NSResponder.cancelOperation(_:)):
            if query.isEmpty { leave() } else if rows.isEmpty { clear() } else { menu.close() }
        default: return false
        }
        return true
    }

    private func pick(_ row: SearchMenu.Row?) {
        picked = row?.id
        // The cursor stays in the field, so VoiceOver has to be told.
        guard let name = row.map({ $0.item?.title ?? $0.recent?.name ?? "" }), !name.isEmpty else { return }
        AccessibilityNotification.Announcement(name).post()
    }
}

/// Takes the mouse's presses, on mouse down: around the field's text, where they put the cursor in it as in the text,
/// and beside the search panel, where they close it as with a menu.
private struct PressArea: NSViewRepresentable {
    var cursor = NSCursor.arrow
    let press: () -> Void

    func makeNSView(context: Context) -> PressView { PressView() }

    func updateNSView(_ view: PressView, context: Context) {
        view.press = press
        view.pointer = cursor
    }

    final class PressView: NSView {
        var press: () -> Void = {}
        var pointer = NSCursor.arrow
        /// The click that brings the window to the front is meant for the field too.
        override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
        override func mouseDown(with event: NSEvent) { press() }
        override func resetCursorRects() { addCursorRect(bounds, cursor: pointer) }
    }
}
