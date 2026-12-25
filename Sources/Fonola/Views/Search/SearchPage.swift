import SwiftUI
import YTMKit

/// The Search page: the field, always at the top; under it the recent searches and YouTube Music's moods and genres,
/// or what was searched for (`SearchView`).
struct SearchPage: View {
    static let moods = PageStore.Key.browse("FEmusic_moods_and_genres", params: nil)

    @Binding var query: String
    /// What the results are for; empty until something's searched for.
    @Binding var submitted: String
    @Binding var context: SearchContext
    /// Changed to put the cursor in the field.
    let focusRequest: Int
    let search: () -> Void
    let kept: PageStore.Kept<BrowsePage>?
    let era: Int
    @State private var clearRequest = 0
    @Environment(Account.self) private var account
    @Environment(Downloads.self) private var downloads
    @Environment(Player.self) private var player
    @Environment(\.page) private var page
    @Environment(\.pageMargins) private var margins

    var body: some View {
        Group {
            if submitted.isEmpty {
                SearchStart(context: $context, recent: account.searches.matching(""), kept: kept, era: era) { again in
                    query = again
                    account.searches.add(again)
                    search()
                }
            } else {
                SearchView(query: submitted, context: $context).id(submitted)
            }
        }
        .topBar(spacing: 12) {
            field.padding(.horizontal, 4).padding(margins)
        }
    }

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
        .frame(height: 38)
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

/// Search before anything's searched for: where to look, the last few searches, then moods and genres.
private struct SearchStart: View {
    @Binding var context: SearchContext
    let recent: [String]
    private let kept: PageStore.Kept<BrowsePage>?
    private let era: Int
    private let again: (String) -> Void
    @State private var shelves: [Shelf]
    @Environment(Account.self) private var account

    init(context: Binding<SearchContext>, recent: [String], kept: PageStore.Kept<BrowsePage>?, era: Int,
         again: @escaping (String) -> Void) {
        _context = context
        self.recent = recent
        self.kept = kept
        self.era = era
        self.again = again
        _shelves = State(initialValue: kept?.page.shelves ?? [])
    }

    var body: some View {
        SteadyScrollView {
            VStack(alignment: .leading, spacing: 24) {
                SearchScopePicker(context: $context)
                if !recent.isEmpty {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Recent").font(.title.bold()).accessibilityAddTraits(.isHeader)
                        ForEach(recent, id: \.self) { query in
                            Button { again(query) } label: {
                                Label(query, systemImage: "clock")
                                    .lineLimit(1)
                                    .padding(.horizontal, 10)
                                    .frame(maxWidth: .infinity, minHeight: 32, alignment: .leading)
                                    .contentShape(.rect)
                            }
                            .buttonStyle(RowButtonStyle())
                            .padding(.horizontal, -10)   // its icon under the heading; the highlight reaches past it
                        }
                    }
                }
                ForEach(shelves) { ButtonShelf(shelf: $0) }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 4)
            .padding(.bottom, 24)
        }
        .task { await load() }
    }

    /// Kept from last time, or read once. Without a connection there are none: the library can still be searched.
    private func load() async {
        guard kept?.isFresh != true, case .browse(let id, _) = SearchPage.moods,
              let page = try? await ytm.browse(id), !Task.isCancelled else { return }
        account.pages.keep(.init(page: page, read: .now), as: SearchPage.moods, era: era)
        let buttons = page.shelves.filter { $0.items.allSatisfy { $0.button != nil } }
        if !shelves.says(theSameAs: buttons) { shelves = buttons }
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
