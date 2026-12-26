import SwiftUI
import YTMKit

/// Home: the search field, always at the top; under it Home's shelves, or what was searched for (`SearchView`). With
/// the cursor in the empty field, the recent searches hang under it.
struct HomePage: View {
    let owner: HomeFeed.Owner
    @Binding var query: String
    /// What the results are for; nil on Home itself.
    let submitted: String?
    @Binding var context: SearchContext
    /// Changed to put the cursor in the field.
    let focusRequest: Int
    let search: () -> Void
    /// Back to Home itself.
    let close: () -> Void
    /// The cursor leaves the field, for the page.
    let leaveField: () -> Void
    @State private var clearRequest = 0
    @State private var leaveRequest = 0
    /// A click on the capsule around the text puts the cursor in it too.
    @State private var clicks = 0
    @State private var hasCursor = false
    /// The recent search ↑ and ↓ have reached.
    @State private var picked: Int?
    @State private var fieldFrame = CGRect.zero
    @Environment(\.isFullScreen) private var isFullScreen
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(Account.self) private var account
    @Environment(Downloads.self) private var downloads
    @Environment(Player.self) private var player
    @Environment(\.page) private var page
    @Environment(\.pageMargins) private var margins
    @Environment(\.pageTop) private var pageTop

    private var showsRecent: Bool { hasCursor && query.isEmpty && !account.searches.all.isEmpty }

    var body: some View {
        ZStack {   // not a Group, whose bar would be another one, without the cursor, for each of the two
            if let submitted {
                SearchView(query: submitted, context: $context).id(submitted)
                    .environment(\.foundBySearch, account.searches)
                    .transition(.identity)
            } else {
                // Signing in or out, or another account, reloads Home, as does Restricted Mode.
                HomeView(owner: owner, feed: account.library.homeFeed(of: owner)).id(owner)
                    .transition(.identity)
            }
        }
        .topBar(spacing: 12, fades: true) {
            VStack(alignment: .leading, spacing: 10) {
                field.onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { fieldFrame = $0 }
                // ⌘F on Albums or Liked Songs looks there first, and says so. The results have their own.
                if submitted == nil, context.scope != .everywhere { SearchScopePicker(context: $context) }
            }
            .padding(.horizontal, 4)
            .padding(margins)
            .padding(.top, isFullScreen ? Self.drop : WindowChrome.pageTop < pageTop ? 0 : Self.lift)
        }
        .overlay { recentSearches }
        .onChange(of: showsRecent) { picked = nil }
    }

    /// Over the page, under the field. A click beside it only closes it, as with a menu.
    private var recentSearches: some View {
        GeometryReader { page in
            let origin = page.frame(in: .global).origin
            ZStack(alignment: .topLeading) {
                if showsRecent {
                    PressArea(press: leave)
                        .padding(.top, max(0, fieldFrame.maxY - origin.y))
                        .accessibilityHidden(true)
                    RecentSearchesList(searches: account.searches, picked: picked, choose: choose)
                        .frame(width: min(RecentSearchesList.width, fieldFrame.width))
                        .offset(x: fieldFrame.minX - origin.x, y: fieldFrame.maxY + 8 - origin.y)
                        .transition(reduceMotion ? .opacity : .opacity.combined(with: .offset(y: -6))
                            .combined(with: .scale(scale: 0.97, anchor: .top)))
                }
            }
            .animation(.snappy(duration: 0.22), value: showsRecent)
        }
    }

    private func leave() {
        leaveRequest += 1
        leaveField()
    }

    private func choose(_ search: RecentSearch) {
        account.searches.add(search)
        switch search {
        case .words(let words):
            query = words
            self.search()
        case .item(let item):
            leave()
            open(item)
        }
    }

    /// ↑ and ↓ go through the recent searches, Return opens the one reached, and Escape closes them.
    private func key(_ selector: Selector) -> Bool {
        guard showsRecent else { return false }
        let all = account.searches.all
        switch selector {
        case #selector(NSResponder.moveDown(_:)): picked = min((picked ?? -1) + 1, all.count - 1)
        case #selector(NSResponder.moveUp(_:)): picked = picked.flatMap { $0 > 0 ? $0 - 1 : nil }
        case #selector(NSResponder.insertNewline(_:)):
            guard let picked, all.indices.contains(picked) else { return false }
            choose(all[picked])
        case #selector(NSResponder.cancelOperation(_:)): leave()
        default: return false
        }
        return true
    }

    private static let fieldHeight: CGFloat = 38
    /// Up beside the window's buttons, on their line, where there's a sidebar for them to be on.
    private static let lift = WindowChrome.buttonsLine - fieldHeight / 2 - WindowChrome.pageTop
    /// Full screen: clear of the menu bar and the window's buttons, which came down over it and took its clicks.
    private static let drop: CGFloat = 16

    /// A soft capsule with the field; ⌘F puts the cursor in it. While it has the cursor, suggestions hang under it.
    private var field: some View {
        HStack(spacing: 10) {
            Image(systemName: "magnifyingglass").foregroundStyle(.secondary).accessibilityHidden(true)
                .allowsHitTesting(false)
            SearchField(text: $query, focusRequest: focusRequest + clicks, clearRequest: clearRequest,
                        leaveRequest: leaveRequest,
                        searchContext: context, subscribed: account.library.subscribedIDs,
                        localHits: { typed in
                            await MusicQuery.Input(query: MusicQuery(typed, context: context),
                                                   library: account.library.searchable, downloads: downloads.index,
                                                   liked: account.liked ?? [],
                                                   history: account.library.history ?? []).hits()
                        },
                        search: search, open: open,
                        link: { target, action in target.perform(action, on: player) { page?.wrappedValue = $0 } },
                        recent: account.searches, cursor: { hasCursor = $0 }, key: key)
            if query.isEmpty {
                Text("⌘F").font(.subheadline).foregroundStyle(.secondary).accessibilityHidden(true)
                    .allowsHitTesting(false)
            } else {   // as in any macOS search field
                Button("Clear Search", systemImage: "xmark.circle.fill", action: clear)
                    .labelStyle(.iconOnly)
                    .buttonStyle(.plain)
                    .pointingHand()
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.horizontal, 14)
        .frame(height: Self.fieldHeight)
        .background { PressArea(cursor: .iBeam) { clicks += 1 } }   // the text alone is half as high as the capsule
        .background(.fill.tertiary, in: .capsule)
    }

    private func clear() {
        clearRequest += 1
        if submitted != nil { close() }
    }

    /// A top hit from the suggestions, or a recent search: a song plays, an artist or album opens.
    private func open(_ hit: ShelfItem) {
        if let track = hit.track {
            TrackActions.play([track], from: track, on: player)
        } else if let target = hit.page {
            page?.wrappedValue = target
        }
    }
}

/// Takes the mouse's presses, on mouse down: around the field's text, where they put the cursor in it as in the text,
/// and beside the recent searches, where they close them as with a menu.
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
