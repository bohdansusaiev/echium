import SwiftUI

enum SidebarItem: Hashable, Codable {
    case home, playlists, allSongs, liked, albums, artists, podcasts, history, downloads, search
    /// An album (`MPREb_…`) or a playlist (`VL…`).
    case collection(String)
    /// An artist (`UC…`).
    case artist(String)
    /// Explore, or a page its shelves open: New releases, Charts, Moods & genres, one mood or genre.
    case browse(String, params: String?)

    /// Whoever a song is by: an artist or a channel, or the podcast (`MPSP…`) an episode is from.
    static func by(_ id: String) -> SidebarItem { id.hasPrefix("MPSP") ? .collection(id) : .artist(id) }

    /// What a search found shows on Home, under the same field.
    var sharedPage: SidebarItem { self == .search ? .home : self }
    /// The search field is on it.
    var hasSearchField: Bool { sharedPage == .home || self == .explore }
}

extension EnvironmentValues {
    /// The page the main window shows: cards and links set it to open theirs.
    @Entry var page: Binding<SidebarItem>?
    /// How far in from the scroll view's sides the page's own column is. Its scroll view runs on under the
    /// sidebar and Up Next to the window's edges, so the blur macOS draws under the top bar spans the window;
    /// its content is kept in the column by content margins, not the safe area (the blur stops at the safe area).
    @Entry var pageMargins = EdgeInsets()
    /// How far under the window's top the page starts.
    @Entry var pageTop = WindowChrome.pageTop
}

extension View {
    /// The page's loading, empty or error state over it, centred on the page's column.
    func pageStatus(@ViewBuilder _ status: () -> some View) -> some View {
        modifier(PageStatus(status: status()))
    }

    /// How many shelf columns fit across the page's column, as it's resized.
    func shelfColumns(_ columns: Binding<Int>) -> some View {
        modifier(ShelfColumns(columns: columns))
    }
}

private struct PageStatus<Status: View>: ViewModifier {
    let status: Status
    @Environment(\.pageMargins) private var margins

    func body(content: Content) -> some View {
        content.overlay { status.padding(margins) }
    }
}

private struct ShelfColumns: ViewModifier {
    @Binding var columns: Int
    @Environment(\.pageMargins) private var margins

    func body(content: Content) -> some View {
        let sides = margins.leading + margins.trailing
        content.onGeometryChange(for: Int.self) { ShelfView.columns(across: $0.size.width - 8 - sides) } action: {
            columns = $0
        }
    }
}

/// The main window, laid out as in the design: the sidebar as a glass panel inset from the
/// window's edges, the page beside it up to the window's top, the player along the bottom, and
/// Up Next at the other side, as the sidebar is at this one.
struct RootView: View {
    private static let panelAnimation = Animation.smooth(duration: 0.4)
    private static let minSidebarWidth: CGFloat = 244
    private static let maxSidebarWidth: CGFloat = 420
    private static let collapsedLeadingInset = WindowChrome.sideInset

    private var effectiveSidebarWidth: CGFloat {
        let room = barIsBetween ? windowWidth - Self.minUpNextRoom - Self.minBarRoom : windowWidth
        let cap = min(Self.maxSidebarWidth, max(Self.minSidebarWidth, min(windowWidth * 0.35, room)))
        return min(max(CGFloat(savedSidebarWidth), Self.minSidebarWidth), cap)
    }

    private var maxUpNextWidth: CGFloat {
        let page: CGFloat = style == .bar || !showsSidebar ? Self.minBarRoom : 360
        return max(WindowChrome.panelWidth, min(640, windowWidth - contentLeading - WindowChrome.sideInset - page))
    }

    private var effectiveUpNextWidth: CGFloat {
        if savedUpNextWidth > 0 {
            return min(max(CGFloat(savedUpNextWidth), WindowChrome.panelWidth), maxUpNextWidth)
        }
        return NowPlayingLayout.proportionalPanelWidth(for: windowWidth, maxPanelWidth: maxUpNextWidth)
    }

    private var contentLeading: CGFloat {
        guard showsSidebar else { return Self.collapsedLeadingInset }
        return effectiveSidebarWidth + Self.besidePanel
    }

    private var contentTrailing: CGFloat {
        showsUpNext ? effectiveUpNextWidth + Self.besidePanel : WindowChrome.sideInset
    }

    /// What a panel at the window's side takes besides its own width.
    private static let besidePanel = 2 * WindowChrome.sidebarInset + (WindowChrome.sidebarFloats ? 8 : 16)
    private static let minUpNextRoom = WindowChrome.panelWidth + 2 * besidePanel
    /// The narrowest the floating bar shows its song in, with the space around it.
    private static let minBarRoom: CGFloat = 504
    /// The floating bar has both the sidebar and Up Next beside it.
    private var barIsBetween: Bool { style == .bar && showsUpNext }

    private var pageReach: CGFloat { 4 + contentLeading }

    private var pageTrailingReach: CGFloat { 4 + contentTrailing }

    /// At the window's other side, from its top to its bottom, as the sidebar is.
    private var upNext: some View {
        let floats = WindowChrome.sidebarFloats
        return UpNextView(reveal: floats ? nil : reveal)
            .linkDrop(.addToQueue, cornerRadius: floats ? WindowChrome.sidebarCornerRadius : 14)
            .frame(width: effectiveUpNextWidth)
            .overlay(alignment: .leading) {
                PanelResizeEdge(
                    width: Binding(get: { Double(effectiveUpNextWidth) }, set: { savedUpNextWidth = $0 }),
                    range: Double(WindowChrome.panelWidth)...Double(maxUpNextWidth), edge: .leading
                ) { savedUpNextWidth = Double(WindowChrome.panelWidth) }
            }
            .padding(WindowChrome.sidebarInset)
            .followsMenuBar(floats ? reveal : nil)
            .frame(maxWidth: .infinity, alignment: .trailing)
            // On its way out too: SwiftUI puts what's leaving at the back.
            .zIndex(1)
            // As far as the player beside it moves, and in step with it.
            // By its own width: `.move` took it the window's, and most of the way was out of sight.
            .transition(reduceMotion ? .opacity
                : .offset(x: effectiveUpNextWidth + 2 * WindowChrome.sidebarInset).animation(Self.panelAnimation))
    }

    @State private var selection = SidebarItem.atLaunch
    /// Pages visited before and after this one, for Back and Forward.
    @State private var back: [Visit] = []
    @State private var forward: [Visit] = []
    @State private var traveling = false
    @State private var places = PagePlaces()
    @State private var showsSidebar = true
    @State private var showsUpNext = false
    @State private var showsNowPlaying = false
    @State private var isFullScreen = false
    /// ⇧⌘S: the + of the player on screen opens Save to Playlist.
    @State private var savesToPlaylist = false
    /// The New Playlist sheet, from ⌘N, the sidebar's +, a song menu or Save Queue as Playlist….
    @State private var newPlaylist: NewPlaylistRequest?
    /// The Open Link sheet, from File › Open Link… (⌘U) or ⌘V with a link copied.
    @State private var openLink: OpenLinkRequest?
    /// Full screen's window buttons coming down with the menu bar.
    @State private var reveal = FullScreenReveal()
    @Environment(Account.self) private var account
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.undoManager) private var undoManager
    @State private var query = ""
    @State private var submittedQuery = ""
    @State private var searchContext = SearchContext()
    @State private var searchFocusRequest = 0
    /// ⌘F on another page: Home opens with the cursor in its field.
    @State private var opensToSearch = false
    @AppStorage("playerStyle") private var style = PlayerStyle.standard
    @AppStorage("sidebarWidth") private var savedSidebarWidth = Double(RootView.minSidebarWidth)
    @AppStorage("upNextPanelWidth") private var savedUpNextWidth = 0.0
    @State private var measuredWidth: CGFloat = 1280
    /// While the window zooms, the width it's on its way to: the panels keep theirs, and so does the page.
    private var windowWidth: CGFloat { WindowZoom.shared.size?.width ?? measuredWidth }
    @FocusState private var pageHasFocus: Bool
    @Namespace private var cover

    var body: some View {
        ZStack(alignment: .topLeading) {
            page
                // Clear of Back, on the page itself so that the one on its way out stays where it is.
                .contentMargins(.top, startsUnderBack ? WindowChrome.barHeight - WindowChrome.stripHeight : 0,
                                for: .scrollContent)
                .environment(\.pagePlace, places.place(of: placeID(selection)))
                .id(selection.sharedPage)
                .transition(.rise(reduceMotion: reduceMotion))
                // Its scroll view runs on under the sidebar and Up Next to the window's edges, its content
                // where it was (pageMargins): the blur macOS draws under the top bar spans a scroll view.
                .contentMargins(.leading, pageReach, for: .scrollContent)
                .contentMargins(.trailing, pageTrailingReach, for: .scrollContent)
                .environment(\.pageMargins,
                             EdgeInsets(top: 0, leading: pageReach, bottom: 0, trailing: pageTrailingReach))
                .environment(\.pageTop, showsSidebar ? WindowChrome.pageTop
                             : WindowChrome.topInset + WindowChrome.toolbarHeight + WindowChrome.panelGap)
                .padding(.leading, -pageReach)
                .padding(.trailing, -pageTrailingReach)
                .padding(.horizontal, 4)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .holdsWhileZooming(sides: contentLeading + contentTrailing)
                .scrollBounceBehavior(.basedOnSize)
                // Up Next or Sidebar coming or going: the page takes its new width at once without
                // wobbling/reflowing mid-way, while the outer container shifts smoothly with the panel.
                .transaction(value: showsUpNext) { $0.animation = nil }
                .transaction(value: showsSidebar) { $0.animation = nil }
                // The window's first focus, and again on each new page (its old one going
                // took focus with it): not the search field (Space would type into it) nor,
                // with keyboard navigation on, Shuffle. defaultFocus alone loses.
                .holdsFocus($pageHasFocus)
                // Again when it's built anew (Home, signing in at launch: its old one going took focus
                // with it, to the sidebar's first row). A moment after: asked for at once, it's ignored
                // when the deployment target is macOS 15, and focus stays where macOS put it.
                .task(id: pageIdentity) {
                    await Task.yield()
                    if opensToSearch {
                        opensToSearch = false
                        searchFocusRequest += 1
                    } else {
                        pageHasFocus = true
                    }
                }
                .linkDrop(.play, cornerRadius: 16)
                .overlay {
                    PageSwipe(canGoBack: !back.isEmpty, canGoForward: !forward.isEmpty,
                              goBack: { travel(from: &back, to: &forward) },
                              goForward: { travel(from: &forward, to: &back) })
                }
            .animation(.spring(duration: 0.4, bounce: 0.2), value: selection)
            .overlay(alignment: .bottom) {   // above the floating bar, centred under the page
                if !showsNowPlaying { PlaylistChangeBanner().padding(.bottom, 22) }
            }
            // Between the sidebar and Up Next.
            .safeAreaInset(edge: .bottom, spacing: 0) {
                // The sidebar's player card hides with the sidebar: the floating bar has the player meanwhile.
                if style == .bar || !showsSidebar { PlayerBar(showsUpNext: $showsUpNext, cover: cover) }
            }
            .padding(.leading, contentLeading)
            .padding(.trailing, contentTrailing)
            // The strip over the page: the page scrolls on under it, its content starting below.
            .topBar(spacing: WindowChrome.panelGap) {
                TopBar(goBack: showsBack ? { travel(from: &back, to: &forward) } : nil,
                       showsSidebar: showsSidebar, showSidebar: { showsSidebar = true },
                       movesWindow: !selection.hasSearchField || !showsSidebar)
                    .animation(reduceMotion ? nil : .easeOut(duration: 0.2), value: showsBack)
                    // Full screen: below the menu bar; with the window's buttons over the page, on a sheet of blur.
                    .background(alignment: .bottom) {
                        if !showsSidebar {
                            MenuBarBackdrop(reveal: reveal,
                                            barHeight: WindowChrome.topInset + WindowChrome.toolbarHeight)
                                .padding(.horizontal, -16)
                        }
                    }
                    .followsMenuBar(reveal)
                    .padding(.leading, contentLeading)
                    .padding(.trailing, contentTrailing)
                    // The window's buttons are over the page then.
                    .background(alignment: .top) { if !showsSidebar { TopBarBackdrop(reveal: reveal) } }
            }
            if showsSidebar {
                Sidebar(selection: $selection, openHome: openHome, cover: cover, showsUpNext: $showsUpNext,
                        reveal: WindowChrome.sidebarFloats ? nil : reveal)
                    .frame(width: effectiveSidebarWidth)
                    .overlay(alignment: .trailing) {
                        PanelResizeEdge(width: $savedSidebarWidth,
                                        range: Double(Self.minSidebarWidth)...Double(Self.maxSidebarWidth),
                                        edge: .trailing)
                    }
                    .padding(WindowChrome.sidebarInset)
                    // Full screen: the window buttons land in its top row.
                    .followsMenuBar(WindowChrome.sidebarFloats ? reveal : nil)
                    .zIndex(1)   // over the page while the cover flies back into its player card
                    .transition(.slide(from: .leading, reduceMotion: reduceMotion)
                        .animation(reduceMotion ? nil : Self.panelAnimation))
            }
            if showsUpNext { upNext }
        }
        // The window's width, whatever is in it: something too wide for a narrow window runs out on the right. Centred,
        // it pushed the sidebar off the left edge, and the sidebar's limit grew with it.
        .frame(minWidth: 0, maxWidth: .infinity, alignment: .topLeading)
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { measuredWidth = $0 }
        .modifier(SidebarFitsWindow(windowWidth: windowWidth, room: barIsBetween ? SidebarFitsWindow.roomBesideUpNext
                                    : SidebarFitsWindow.roomForSidebar, showsSidebar: $showsSidebar))
        .animation(reduceMotion ? nil : Self.panelAnimation, value: showsUpNext)
        .animation(reduceMotion ? nil : Self.panelAnimation, value: showsSidebar)
        // Not on the page itself: a view of AppKit's there had VoiceOver read the page before the sidebar.
        .background { WindowWash().crossfadesPage(on: showsUpNext, duration: 0.24) }
        .background {
            Button("Search") { openSearch(in: SearchContext(for: selection)) }
            .keyboardShortcut("f")
            .buttonStyle(.plain)
            .opacity(0)
            .accessibilityHidden(true)
        }
        .ignoresSafeArea()
        .toolbar {
            // Keep a permanent 1×1 principal item so macOS always uses the tall toolbar titlebar
            // (locking the traffic lights to x=19..79, y=19..33 in every state and avoiding any
            // titlebar-height jump when Now Playing closes), without overlapping the collapsed
            // sidebar toggle or Now Playing's close button at x=104..140.
            ToolbarItem(placement: .principal) {
                FullScreenToolbarHook(reveal: reveal)
                    .frame(width: 1, height: 1)
                    .accessibilityHidden(true)
            }
            .sharedBackgroundHidden()
            // Now Playing's Close, just after the window's buttons: the toolbar takes clicks there. In full
            // screen it comes down with the menu bar, beside them, while the header's steps back (NowPlayingView).
            if showsNowPlaying {
                ToolbarItem(placement: .navigation) {
                    Button("Close Now Playing", systemImage: "chevron.down") { showsNowPlaying = false }
                        .keyboardShortcut(isFullScreen ? nil : .cancelAction)
                        .onDarkPage()
                }
            }
        }
        .toolbar(removing: .title)
        .toolbarBackgroundVisibility(.hidden, for: .windowToolbar)
        // Full screen: no band (FullScreenToolbarHook). The window buttons come down with the menu
        // bar; the sidebar and the bar of controls move down for them, the page stays still.
        .windowToolbarFullScreenVisibility(.onHover)
        .background { FullScreenReader(isFullScreen: $isFullScreen) }
        .onChange(of: showsNowPlaying) { _, shows in
            if !shows { pageHasFocus = true }   // back to the page, not the toolbar's first button
        }
        .onChange(of: selection) { old, new in
            defer { leaveSearch(from: old, to: new) }
            if traveling {
                traveling = false
            } else {
                back.append(Visit(page: old, query: submittedQuery, context: searchContext, place: places.previous))
                forward.removeAll()
            }
        }
        .onChange(of: selection) { _, page in page.remember() }
        .onChange(of: account.identity) { old, new in
            // Another account: Home, and Back starts over (a page of the last one's may not be this one's).
            guard old != nil, new != nil else { return }
            if selection != .home {
                traveling = true
                selection = .home
            }
            back.removeAll()
            forward.removeAll()
        }
        .modifier(HoldsVolumePanel())
        .modifier(AccountSheets())
        .overlay {
            if showsNowPlaying {
                // A quick fade, while the cover flies between the player and its place here.
                ZStack(alignment: .bottom) {
                    NowPlayingView(cover: cover).ignoresSafeArea()
                    PlaylistChangeBanner().padding(.bottom, 22).modifier(FadesAroundCover())
                }
                .accessibilityElement(children: .contain)
                .accessibilityAddTraits(.isModal)   // VoiceOver would still read the page it covers
                .transition(.nowPlaying(reduceMotion: reduceMotion))
            }
        }
        .animation(.spring(duration: 0.4, bounce: 0.15), value: showsNowPlaying)
        .environment(\.showsNowPlaying, $showsNowPlaying)
        .environment(\.isFullScreen, isFullScreen)
        .environment(reveal)
        .environment(\.page, $selection)
        .environment(\.saveToPlaylistRequest, $savesToPlaylist)
        .environment(\.newPlaylist, $newPlaylist)
        .sheet(item: $newPlaylist, content: NewPlaylistSheet.init)
        .openLinkSheet($openLink)
        .focusedSceneValue(\.nowPlaying, $showsNowPlaying)
        .focusedSceneValue(\.showsSidebar, $showsSidebar)
        .focusedSceneValue(\.travel, pageTravel)
        .focusedSceneValue(\.saveToPlaylist, $savesToPlaylist)
        .focusedSceneValue(\.newPlaylist, $newPlaylist)
        // Save to Playlist's changes go on this window's undo list, wherever they were made.
        .onChange(of: undoManager, initial: true) { account.saver.undoManager = undoManager }
        #if DEBUG
        .modifier(DevWindowHooks(selection: $selection, showsSidebar: $showsSidebar, showsUpNext: $showsUpNext,
                                 showsNowPlaying: $showsNowPlaying, query: $query,
                                 submittedQuery: submittedQuery, search: search, travel: pageTravel))
        #endif
    }
}

private extension RootView {
    /// A page as it was left: a search with its words, scope and filter.
    private struct Visit {
        let page: SidebarItem
        let query: String
        let context: SearchContext
        let place: PagePlace
    }

    /// Whose place it is: each search is a page of its own.
    private func placeID(_ page: SidebarItem) -> AnyHashable {
        [page, page == .search ? submittedQuery : ""] as [AnyHashable]
    }

    /// Which page shows, and what builds it anew in place (`page`'s ids).
    var pageIdentity: [AnyHashable] { [selection.sharedPage, account.homeOwner] }

    @ViewBuilder var page: some View {
        switch selection {
        case .home, .search:
            HomePage(owner: account.homeOwner, query: $query,
                     submitted: selection == .search && !submittedQuery.isEmpty ? submittedQuery : nil,
                     context: $searchContext, focusRequest: searchFocusRequest, search: search,
                     close: { selection = .home }, leaveField: { pageHasFocus = true })
        case .explore:
            SearchablePage(query: $query, context: $searchContext, focusRequest: searchFocusRequest, search: search,
                           leaveField: { pageHasFocus = true }) { ExploreView(pages: account.pages) }
        case .playlists:
            PlaylistsView()
        case .allSongs:
            AllSongsView()
        case .liked:
            LikedSongsView()
        case .albums:
            LibraryView(section: .albums, title: "Albums").id(account.identity)
        case .artists:
            LibraryView(section: .artists, title: "Artists").id(account.identity)
        case .podcasts:
            PodcastsView().id(account.identity)
        case .history:
            HistoryView()
        case .downloads:
            DownloadsView()
        case .collection(let id):
            CollectionView(browseID: id, kept: account.pages.page(.collection(id)), era: account.pages.era)
        case .artist(let id):
            ArtistView(browseID: id, kept: account.pages.page(.artist(id)), era: account.pages.era)
        case .browse(let id, let params):
            BrowseView(browseID: id, params: params, kept: account.pages.page(.browse(id, params: params)),
                       era: account.pages.era)
        }
    }

    /// A page opened from another, not one of the sidebar's own: Back is over it.
    private var isOpenedFromAnother: Bool {
        switch selection {
        case .explore: false
        case .collection, .artist, .browse: true
        default: false
        }
    }

    private var showsBack: Bool { isOpenedFromAnother && !back.isEmpty }

    /// An artist's page has its picture there.
    private var startsUnderBack: Bool {
        if case .artist = selection { return false }
        return isOpenedFromAnother && showsSidebar
    }

    private var pageTravel: PageTravel {
        PageTravel(canGoBack: !back.isEmpty, canGoForward: !forward.isEmpty,
                   goBack: { travel(from: &back, to: &forward) }, goForward: { travel(from: &forward, to: &back) })
    }

    /// Home's row: Home itself, whatever was searched for.
    func openHome() {
        query = ""
        selection = .home
    }

    /// ⌘F: Home's field, looking where the page it's pressed on is from (Liked Songs, Albums). On Home or
    /// Explore already, the cursor goes in the field there.
    func openSearch(in context: SearchContext) {
        guard !selection.hasSearchField else { return searchFocusRequest += 1 }
        query = ""
        searchContext = context
        opensToSearch = true
        selection = .home
    }

    /// Away from what was searched for, the next search starts afresh.
    func leaveSearch(from old: SidebarItem, to new: SidebarItem) {
        guard old.hasSearchField, new != .search else { return }
        query = ""
        searchContext = SearchContext()
    }

    func search() {
        guard !query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return }
        if !selection.hasSearchField { searchContext = SearchContext(for: selection) }
        submittedQuery = query
        selection = .search
    }

    /// Back or Forward: the page we leave goes on the other list.
    private func travel(from: inout [Visit], to: inout [Visit]) {
        guard let page = from.popLast() else { return }
        to.append(Visit(page: selection, query: submittedQuery, context: searchContext, place: places.current))
        if page.page == .search {
            submittedQuery = page.query
            searchContext = page.context
            query = page.query
        }
        traveling = true
        page.place.comeBack()
        places.show(placeID(page.page), at: page.place)
        // A page been to before is there at once; only a new one rises in.
        var atOnce = Transaction()
        atOnce.disablesAnimations = true
        withTransaction(atOnce) { selection = page.page }
    }
}
