import SwiftUI
import YTMKit

/// Search before anything's searched for: the last few searches in a row, then what's new, as in
/// YouTube Music's Explore.
struct SearchStart: View {
    @Binding var context: SearchContext
    let recent: [String]
    let pages: PageStore
    let again: (String) -> Void
    @State private var shelves: [ExploreShelf]
    @State private var columns = 6
    @State private var loading = false

    init(context: Binding<SearchContext>, recent: [String], pages: PageStore, again: @escaping (String) -> Void) {
        _context = context
        self.recent = recent
        self.pages = pages
        self.again = again
        _shelves = State(initialValue: Explore(pages).shelves)
    }

    var body: some View {
        SteadyScrollView {
            Group {
                if #available(macOS 27, *) {   // as BrowseView
                    LazyVStack(alignment: .leading, spacing: 24) { content }
                } else {
                    VStack(alignment: .leading, spacing: 24) { content }
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
            .padding(.horizontal, 4)
            .padding(.bottom, 24)
        }
        .shelfColumns($columns)
        .pageStatus { if shelves.isEmpty, loading { ProgressView() } }
        .task { await load() }
    }

    @ViewBuilder private var content: some View {
        // ⌘F on Albums or Liked Songs looks there first, and says so.
        if context.scope != .everywhere { SearchScopePicker(context: $context) }
        if !recent.isEmpty { RecentSearchesRow(recent: recent, again: again) }
        ForEach(shelves) { item in
            BrowseShelf(shelf: item.shelf, columns: columns, opens: item.opens)
        }
    }

    /// Kept from last time, or read once. Without a connection there are none: the library can still be searched.
    private func load() async {
        loading = true
        defer { loading = false }
        guard let new = await Explore(pages).read(), !Task.isCancelled else { return }
        if !shelves.map(\.shelf).says(theSameAs: new.map(\.shelf)) { shelves = new }
    }
}

/// The last searches, one click from being run again. As many as fit.
private struct RecentSearchesRow: View {
    let recent: [String]
    let again: (String) -> Void

    var body: some View {
        ScrollView(.horizontal) {
            HStack(spacing: 8) {
                ForEach(recent, id: \.self) { query in
                    Button { again(query) } label: {
                        Label(query, systemImage: "clock")
                            .lineLimit(1)
                            .frame(maxWidth: 220)
                            .fixedSize()
                            .padding(.horizontal, 12)
                            .frame(height: 28)
                    }
                    .buttonStyle(ChipButtonStyle(cornerRadius: 14))
                }
            }
        }
        .contentMargins(.horizontal, 0, for: .scrollContent)
        .scrollIndicators(.never)
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Recent searches")
    }
}

/// A shelf of Search's first page, and the page its See all opens.
struct ExploreShelf: Identifiable {
    let shelf: Shelf
    var opens: SidebarItem?
    var id: UUID { shelf.id }
}

/// YouTube Music's Explore as Search shows it: the pages behind its big buttons (New releases, Charts) as a shelf each,
/// then its own shelves. A page that couldn't be read keeps its button.
@MainActor struct Explore {
    private static let page = PageStore.Key.browse("FEmusic_explore", params: nil)
    private static let moods = "FEmusic_moods_and_genres"
    /// A chart is a taste of its page: three rows of two.
    private static let songs = 6
    let pages: PageStore

    init(_ pages: PageStore) { self.pages = pages }

    /// What's kept from the last time.
    var shelves: [ExploreShelf] {
        guard let explore: BrowsePage = pages.page(Self.page)?.page else { return [] }
        return shelves(of: explore) { (pages.page(Self.key($0)) as PageStore.Kept<BrowsePage>?)?.page }
    }

    /// Nil when there's no connection.
    func read() async -> [ExploreShelf]? {
        guard let explore = await page(Self.page) else { return nil }
        let leads = Self.leads(of: explore)
        await withTaskGroup(of: Void.self) { group in
            for lead in leads { group.addTask { _ = await page(Self.key(lead)) } }
        }
        return shelves(of: explore) { (pages.page(Self.key($0)) as PageStore.Kept<BrowsePage>?)?.page }
    }

    private static func key(_ button: BrowseButton) -> PageStore.Key {
        .browse(button.browseID, params: button.params)
    }

    /// Its big buttons but Moods & genres, which has a shelf of its own.
    private static func leads(of explore: BrowsePage) -> [BrowseButton] {
        explore.shelves.first { $0.title == nil }?.items.compactMap(\.button).filter { $0.browseID != moods } ?? []
    }

    /// Kept from a moment ago, or read now; an old one where it can't be.
    private func page(_ key: PageStore.Key) async -> BrowsePage? {
        let kept: PageStore.Kept<BrowsePage>? = pages.page(key), era = pages.era
        guard kept?.isFresh != true, case .browse(let id, let params) = key,
              let new = try? await ytm.browse(id, params: params) else { return kept?.page }
        pages.keep(.init(page: new, read: .now), as: key, era: era)
        return new
    }

    func shelves(of explore: BrowsePage, page: (BrowseButton) -> BrowsePage?) -> [ExploreShelf] {
        var all: [ExploreShelf] = [], left: [ShelfItem] = []
        for lead in Self.leads(of: explore) {
            guard let shelf = page(lead)?.shelves.first(where: { !$0.items.isEmpty && $0.look != .buttons }) else {
                left.append(.button(lead))
                continue
            }
            let items = shelf.look == .chart ? Array(shelf.items.prefix(Self.songs)) : shelf.items
            all.append(ExploreShelf(shelf: Shelf(title: lead.title, items: items),
                                    opens: .browse(lead.browseID, params: lead.params)))
        }
        if !left.isEmpty { all.insert(ExploreShelf(shelf: Shelf(title: nil, items: left)), at: 0) }
        return all + explore.shelves.filter { $0.title != nil }.map { ExploreShelf(shelf: $0) }
    }
}
