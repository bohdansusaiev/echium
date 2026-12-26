import SwiftUI
import YTMKit

extension SidebarItem {
    /// YouTube Music's Explore, a page of its own in the sidebar. An older Fonola opens it from where it was left.
    static let explore = SidebarItem.browse("FEmusic_explore", params: nil)
}

/// What's new, as in YouTube Music's Explore.
struct ExploreView: View {
    let pages: PageStore
    @State private var shelves: [ExploreShelf]
    @State private var columns = 6
    @State private var loading = true

    init(pages: PageStore) {
        self.pages = pages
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
        .pageStatus {
            if shelves.isEmpty {
                if loading {
                    ProgressView()
                } else {
                    ContentUnavailableView("Couldn't load Explore", systemImage: "wifi.exclamationmark",
                                           description: Text("Check your internet connection, then try again."))
                }
            }
        }
        .navigationTitle("Explore")
        .task { await load() }
    }

    @ViewBuilder private var content: some View {
        Text("Explore").font(.largeTitle.bold()).accessibilityAddTraits(.isHeader)
        ForEach(shelves) { item in
            BrowseShelf(shelf: item.shelf, columns: columns, opens: item.opens)
        }
    }

    /// Kept from last time, or read once.
    private func load() async {
        loading = true
        defer { loading = false }
        guard let new = await Explore(pages).read(), !Task.isCancelled else { return }
        if !shelves.map(\.shelf).says(theSameAs: new.map(\.shelf)) { shelves = new }
    }
}

/// A shelf of Explore, and the page its See all opens.
struct ExploreShelf: Identifiable {
    let shelf: Shelf
    var opens: SidebarItem?
    var id: UUID { shelf.id }
}

/// YouTube Music's Explore as Fonola shows it: the pages behind its big buttons (New releases, Charts) as a shelf each,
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
