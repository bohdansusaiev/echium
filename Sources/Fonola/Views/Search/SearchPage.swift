import SwiftUI
import YTMKit

/// The Search page: the field, always at the top; under it the recent searches and what's new (`SearchStart`),
/// or what was searched for (`SearchView`).
struct SearchPage: View {
    @Binding var query: String
    /// What the results are for; empty until something's searched for.
    @Binding var submitted: String
    @Binding var context: SearchContext
    /// Changed to put the cursor in the field.
    let focusRequest: Int
    let search: () -> Void
    @State private var clearRequest = 0
    /// A click on the capsule around the text puts the cursor in it too.
    @State private var clicks = 0
    @Environment(\.isFullScreen) private var isFullScreen
    @Environment(Account.self) private var account
    @Environment(Downloads.self) private var downloads
    @Environment(Player.self) private var player
    @Environment(\.page) private var page
    @Environment(\.pageMargins) private var margins
    @Environment(\.pageTop) private var pageTop

    var body: some View {
        Group {
            if submitted.isEmpty {
                SearchStart(context: $context, recent: account.searches.matching(""), pages: account.pages) { again in
                    query = again
                    account.searches.add(again)
                    search()
                }
            } else {
                SearchView(query: submitted, context: $context).id(submitted)
            }
        }
        .topBar(spacing: 12, fades: true) {
            field
                .padding(.horizontal, 4)
                .padding(margins)
                .padding(.top, isFullScreen ? Self.drop : WindowChrome.pageTop < pageTop ? 0 : Self.lift)
        }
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
                        searchContext: context, subscribed: account.library.subscribedIDs,
                        localHits: { typed in
                            await MusicQuery.Input(query: MusicQuery(typed, context: context),
                                                   library: account.library.searchable, downloads: downloads.index,
                                                   liked: account.liked ?? [],
                                                   history: account.library.history ?? []).hits()
                        },
                        search: search, open: open,
                        link: { target, action in target.perform(action, on: player) { page?.wrappedValue = $0 } },
                        recent: account.searches)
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
        .background { FieldClickArea { clicks += 1 } }   // the text alone is half as high as the capsule
        .background(.fill.tertiary, in: .capsule)
    }

    private func clear() {
        clearRequest += 1
        submitted = ""
    }

    /// A top hit from the suggestions: a song plays, an artist or album opens.
    private func open(_ hit: ShelfItem) {
        if let track = hit.track {
            TrackActions.play([track], from: track, on: player)
        } else if let target = hit.page {
            page?.wrappedValue = target
        }
    }
}

/// Around a text field's text, inside its capsule: a press puts the cursor in the field, on mouse down as in the text.
private struct FieldClickArea: NSViewRepresentable {
    let press: () -> Void

    func makeNSView(context: Context) -> ClickView { ClickView() }
    func updateNSView(_ view: ClickView, context: Context) { view.press = press }

    final class ClickView: NSView {
        var press: () -> Void = {}
        /// The click that brings the window to the front is meant for the field too.
        override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
        override func mouseDown(with event: NSEvent) { press() }
        override func resetCursorRects() { addCursorRect(bounds, cursor: .iBeam) }
    }
}

/// Where to search: everywhere, or a part of what's on this Mac or in the account.
struct SearchScopePicker: View {
    @Binding var context: SearchContext
    @Environment(Account.self) private var account
    /// Started from Liked Songs, they stay among the choices.
    @State private var offersLiked = false

    var body: some View {
        Picker("Scope", selection: $context.scope) {
            ForEach(scopes, id: \.self) { Text($0.label).tag($0) }
        }
        .pickerStyle(.segmented)
        .labelsHidden()
        .fixedSize()
        .onChange(of: context.scope, initial: true) { if context.scope == .liked { offersLiked = true } }
    }

    private var scopes: [SearchScope] {
        var scopes: [SearchScope] = [.everywhere, .library, .downloads]
        if account.isSignedIn || context.scope == .history { scopes.append(.history) }
        if offersLiked || context.scope == .liked { scopes.append(.liked) }
        return scopes
    }
}
