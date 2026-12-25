import SwiftUI
import YTMKit

/// The Search page: the field, always at the top; under it the recent searches and what's new (`SearchStart`),
/// or what was searched for (`SearchView`).
struct SearchPage: View {
    /// Wide enough for any search; the rest of its line moves the window.
    private static let fieldWidth: CGFloat = 640

    @Binding var query: String
    /// What the results are for; empty until something's searched for.
    @Binding var submitted: String
    @Binding var context: SearchContext
    /// Changed to put the cursor in the field.
    let focusRequest: Int
    let search: () -> Void
    @State private var clearRequest = 0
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
        .topBar(spacing: 12) {
            HStack(spacing: 0) {
                field.frame(maxWidth: Self.fieldWidth).layoutPriority(1)
                Color.clear.titleBarArea()
            }
            .frame(height: Self.fieldHeight)
            .padding(.horizontal, 4)
            .padding(margins)
            .padding(.top, WindowChrome.pageTop < pageTop ? 0 : Self.lift)
        }
    }

    private static let fieldHeight: CGFloat = 38
    /// Up beside the window's buttons, on their line, where there's a sidebar for them to be on.
    private static let lift = WindowChrome.buttonsLine - fieldHeight / 2 - WindowChrome.pageTop

    /// A soft capsule with the field; ⌘F puts the cursor in it. While it has the cursor, suggestions hang under it.
    private var field: some View {
        HStack(spacing: 10) {
            Image(systemName: "magnifyingglass").foregroundStyle(.secondary).accessibilityHidden(true)
            SearchField(text: $query, focusRequest: focusRequest, clearRequest: clearRequest,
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
