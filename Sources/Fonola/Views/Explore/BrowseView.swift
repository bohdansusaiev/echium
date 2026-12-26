import SwiftUI
import YTMKit

/// The pages Explore's shelves open (New releases, Charts, Moods & genres, one mood or genre), as in the design: a
/// heading, songs as a numbered chart two across, moods and genres as coloured chips, everything else as shelves.
struct BrowseView: View {
    let browseID: String
    let params: String?
    @State private var page: BrowsePage?
    @State private var error: String?
    @State private var columns = 6
    @Environment(Account.self) private var account
    private let kept: PageStore.Kept<BrowsePage>?
    private let era: Int

    init(browseID: String, params: String? = nil, kept: PageStore.Kept<BrowsePage>? = nil, era: Int = 0) {
        self.browseID = browseID
        self.params = params
        self.kept = kept
        self.era = era
        _page = State(initialValue: kept?.page)
    }

    var body: some View {
        SteadyScrollView {
            Group {
                // Lazy: all of a page's shelves at once kept the main thread three frames. Before macOS 27 a lazy
                // stack guesses the heights it hasn't shown, and Back lands beside where the page was left.
                if #available(macOS 27, *) {
                    LazyVStack(alignment: .leading, spacing: 24) { shelves }
                } else {
                    VStack(alignment: .leading, spacing: 24) { shelves }
                        .frame(maxWidth: .infinity, alignment: .leading)   // as wide as a lazy one, for the columns
                }
            }
            .padding(.horizontal, 4)
            .padding(.bottom, 24)
        }
        .shelfColumns($columns)
        .pageStatus {
            if let error {
                ContentUnavailableView("Couldn't load this page", systemImage: "wifi.exclamationmark",
                                       description: Text(error))
            } else if page == nil {
                ProgressView()
            } else if page?.shelves.isEmpty == true {
                ContentUnavailableView("Nothing here yet", systemImage: "music.note")
            }
        }
        .task(id: [browseID, params]) { await load() }
    }

    @ViewBuilder private var shelves: some View {
        if let heading = page?.title {
            Text(heading).font(.largeTitle.bold()).accessibilityAddTraits(.isHeader)
        }
        ForEach(page?.shelves ?? []) { BrowseShelf(shelf: $0, columns: columns) }
    }

    private func load() async {
        guard page == nil || kept?.isFresh != true else { return }
        error = nil
        do {
            let new = try await ytm.browse(browseID, params: params)
            try Task.checkCancellation()
            account.pages.keep(.init(page: new, read: .now), as: .browse(browseID, params: params), era: era)
            if page?.shelves.says(theSameAs: new.shelves) != true { page = new }
        } catch is CancellationError {
        } catch where page != nil {   // last time's stays
        } catch {
            self.error = error.localizedDescription
        }
    }
}

/// One shelf of such a page, by what's in it.
struct BrowseShelf: View {
    let shelf: Shelf
    let columns: Int
    /// The page See all opens, where there's one.
    var opens: SidebarItem?

    var body: some View {
        VStack(alignment: .leading) {
            switch shelf.look {
            case .buttons: ButtonShelf(shelf: shelf)
            case .chart: ChartShelf(shelf: shelf, opens: opens)
            case .cards: ShelfView(shelf: shelf, columns: columns, opens: opens)
            }
        }
    }
}

extension Shelf {
    enum Look { case buttons, chart, cards }

    /// Buttons as chips, songs as a chart; videos, albums and the rest as cards.
    var look: Look {
        if items.allSatisfy({ $0.button != nil }) { return .buttons }
        let tracks = items.compactMap(\.track)
        return tracks.count == items.count && !tracks.allSatisfy(\.isVideo) ? .chart : .cards
    }
}
