import SwiftUI
import YTMKit

/// The sidebar: a glass panel inset from the window's edges, holding the window's own close,
/// minimise and zoom buttons, and the pages.
struct Sidebar: View {
    @Binding var selection: SidebarItem
    /// Search's row: its page, with nothing searched for yet.
    let openSearch: () -> Void
    let cover: Namespace.ID
    @Binding var showsUpNext: Bool
    /// Full screen: what's in it moves down for the window's buttons, its glass staying at the top. Nil while it
    /// floats: then it all moves, from outside.
    var reveal: FullScreenReveal?
    @Environment(\.sidebarRowSize) private var rowSize
    @Environment(\.appearsActive) private var appearsActive
    @Environment(Account.self) private var account
    @AppStorage("playerStyle") private var style = PlayerStyle.toolbar
    @AppStorage("sidebarShowsPlaylists") private var showsPlaylists = true
    @AppStorage(HiddenSidebarEntries.key) private var hidden = HiddenSidebarEntries()
    @Environment(Downloads.self) private var downloads
    @Environment(Player.self) private var player
    @State private var signingIn = false
    /// The Playlists heading's +: the New Playlist sheet, for an empty one.
    @Environment(\.newPlaylist) private var newPlaylistSheet
    @Environment(\.openLink) private var openLink
    /// The playlist whose name is being changed in its row.
    @State private var renaming: String?
    /// The playlist songs are being dragged over.
    @State private var dropTarget: String?
    /// The playlist Delete Playlist… asks about.
    @State private var doomed: PlaylistCard?
    @State private var confirmingDelete = false

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Color.clear
                .frame(height: 34)   // the window's buttons sit here
                .titleBarArea()
            ScrollView {
                // Only the playlists are lazy, in a stack of their own, where every row is as tall as the next. With
                // the headings among them SwiftUI guessed the height, and changed its guess every frame: the end of
                // the list kept moving away, at 50% CPU.
                VStack(alignment: .leading, spacing: 2) {
                    row(.search, Text("Search"), "magnifyingglass", action: openSearch)
                    row(.home, Text("Home"), "house")
                    if hidden[shows: .explore] { row(for: .explore) }
                    if account.isSignedIn || account.isSigningBackIn {
                        library(hidden.shown(of: SidebarEntry.library))
                        if hidden[shows: .allPlaylists] || hidden[shows: .playlists] {
                            PlaylistsHeading(showsPlaylists: $showsPlaylists, newPlaylist: newPlaylist)
                            if showsPlaylists { playlists }
                        }
                    } else {
                        // Downloading works without an account, so what's downloaded is here without one.
                        if !downloads.index.items.isEmpty { library(hidden.shown(of: [.downloads])) }
                        signInOffer.padding(.top, 14)
                    }
                }
            }
            .scrollIndicators(.never)
            .scrollBounceBehavior(.basedOnSize)
            .contextMenu { SidebarEntryMenu() }   // rows have their own; also when there's hardly a row left
            if style == .sidebar { SidebarPlayerCard(cover: cover, showsUpNext: $showsUpNext) }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 14)
        .frame(maxHeight: .infinity, alignment: .top)
        .followsMenuBar(reveal)
        .modifier(SidebarSurface(floats: WindowChrome.sidebarFloats))
        .confirmsDeletion(of: doomed, isPresented: $confirmingDelete) { gone in
            if selection == .collection(gone.browseID) { selection = .home }
        }
        .sheet(isPresented: $signingIn) { SignInSheet() }
    }

    private func newPlaylist() { newPlaylistSheet?.wrappedValue = NewPlaylistRequest() }

    private func heading(_ title: LocalizedStringKey) -> some View {
        Text(title)
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(.secondary)
            .modifier(SidebarHeadingShape())
            .accessibilityAddTraits(.isHeader)
    }

    /// The Library section, without its heading when nothing in it shows.
    @ViewBuilder private func library(_ entries: [SidebarEntry]) -> some View {
        if !entries.isEmpty { heading("Library") }
        ForEach(entries) { entry in
            row(for: entry).overlay(alignment: .trailing) {
                if entry == .downloads {
                    SidebarDownloadsProgress { selection = .downloads }.padding(.trailing, 8)
                }
            }
        }
    }

    @ViewBuilder private var playlists: some View {
        if hidden[shows: .allPlaylists] { row(for: .allPlaylists) }
        if hidden[shows: .playlists] { eachPlaylist }
    }

    @ViewBuilder private var eachPlaylist: some View {
        if account.playlists.isEmpty, account.isLoadingLibrary || account.isSigningBackIn {
            PlaylistRowsLoading()
        }
        LazyVStack(alignment: .leading, spacing: 2) {
            ForEach(account.playlists, id: \.browseID) { playlist in
                if renaming == playlist.browseID {
                    PlaylistRenameField(playlist: playlist) { renaming = nil }
                } else {
                    row(.collection(playlist.browseID), Text(verbatim: playlist.title),
                        "music.note.list", takesSongs: dropTarget == playlist.browseID)
                        .contextMenu { playlistMenu(playlist) }
                        .onDrop(of: [SongDrag.type, .url],
                                delegate: PlaylistSongDrop(playlist: playlist, target: $dropTarget) {
                                    save($0, to: playlist)
                                } link: { save($0, to: playlist) })
                }
            }
        }
    }

    /// A row that can be hidden.
    @ViewBuilder private func row(for entry: SidebarEntry) -> some View {
        if let page = entry.page {
            row(page, Text(entry.title), entry.icon).contextMenu { SidebarEntryMenu(entry: entry) }
        }
    }

    /// A page's row; a playlist's, whose name isn't ours to localise, comes as `Text(verbatim:)`.
    /// `takesSongs`: songs are being dragged over it, as Finder's sidebar shows a folder about to take files.
    private func row(_ item: SidebarItem, _ title: Text, _ icon: String, takesSongs: Bool = false,
                     action: (() -> Void)? = nil) -> some View {
        let selected = selection == item
        let metrics = SidebarRowMetrics(rowSize)
        return Button { if let action { action() } else { selection = item } } label: {
            HStack(spacing: 10) {
                SidebarIcon(name: icon, isOnAccent: takesSongs)
                title
                    .font(.system(size: metrics.text, weight: selected || takesSongs ? .semibold : .regular))
                    .lineLimit(1)
            }
            .foregroundStyle(takesSongs ? AnyShapeStyle(OnAccent())
                             : appearsActive ? AnyShapeStyle(TextOnGlass()) : AnyShapeStyle(.secondary))
            .padding(.horizontal, 10)
            .frame(maxWidth: .infinity, minHeight: metrics.height, alignment: .leading)
            .background(.tint.opacity(takesSongs ? 1 : 0), in: .rect(cornerRadius: 10))
            .contentShape(.rect)
        }
        .buttonStyle(RowButtonStyle(isSelected: selected))
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    /// Songs let go on a playlist's row.
    private func save(_ songs: [Track], to playlist: PlaylistCard) {
        let saver = account.saver
        Task { await saver.add(songs.map(QueueItem.init), to: playlist) }
    }

    /// A link let go on a playlist: its song goes in, or an album's or playlist's songs. One that won't play, or
    /// isn't YouTube, opens the Open Link sheet, which says why.
    private func save(_ url: URL, to playlist: PlaylistCard) {
        let text = url.absoluteString
        Task {
            do {
                guard let link = YouTubeLink(text) else { throw URLError(.unsupportedURL) }
                save(try await ytm.open(link).songs(), to: playlist)
            } catch {
                openLink?.wrappedValue = OpenLinkRequest(text: text)
            }
        }
    }

    /// A playlist row's right-click menu: Rename for the account's own, then its link.
    @ViewBuilder private func playlistMenu(_ playlist: PlaylistCard) -> some View {
        if playlist.isEditable {
            Button("Rename", systemImage: "pencil") { renaming = playlist.browseID }
            Divider()
        }
        if let link = playlist.link { PlaylistLinkItems(link: link) }
        if playlist.isEditable {
            Divider()
            Button("Delete Playlist…", systemImage: "trash", role: .destructive) {
                doomed = playlist
                confirmingDelete = true
            }
        } else if account.isInLibrary(.playlist(playlist)) == true {
            Divider()
            Button("Remove from Library", systemImage: "bookmark.slash") {
                account.setInLibrary(.playlist(playlist), false)
            }
        }
    }

    private var signInOffer: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Your library").fontWeight(.semibold)
            Text("Sign in to see your playlists, likes and history.")
                .font(.callout)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            Button("Sign In…") { signingIn = true }
                .buttonStyle(.prominent)
                .buttonBorderShape(.capsule)
                .controlSize(.small)
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.fill.tertiary, in: .rect(cornerRadius: 14))
        .padding(.horizontal, 4)
    }
}

enum WindowChrome {
    static let toolbarHeight: CGFloat = 44
    /// The bar's centre is the window's close, minimise and zoom buttons' (y 19–33), as macOS 26 draws a toolbar.
    static let topInset: CGFloat = 26 - toolbarHeight / 2
    /// Full height of the top bar strip, symmetric around y = 26 so controls sit vertically centered.
    static let barHeight: CGFloat = toolbarHeight + 2 * topInset
    static let panelGap: CGFloat = 10
    static let sideInset: CGFloat = 16
    static let panelWidth: CGFloat = 304
    /// Up Next's and Now Playing's panels, and the sidebar's: they sit just inside the window's corners, which
    /// macOS 26 rounds far more than macOS 15 does (10 pt), and macOS 27 less again.
    static let panelCornerRadius: CGFloat =
        if #available(macOS 27, *) { 14 } else if #available(macOS 26, *) { 24 } else { 10 }
    /// macOS 27's sidebars reach the window's edges; macOS 26's float inside them.
    static let sidebarFloats = if #available(macOS 27, *) { false } else { true }
    static let sidebarCornerRadius: CGFloat = if #available(macOS 26, *) { 22 } else { 10 }
}

/// The bar across the top of the content: Back and Forward, the player's groups in the middle,
/// the account at the end. Its empty parts act as a title bar: drag, double-click to zoom.
struct TopBar: View {
    /// Available bar width below which Shuffle, Repeat, Lyrics and Mini Player fold into More so the
    /// song display keeps enough room without clipping the window.
    static let compactThreshold: CGFloat = 790
    /// Room for the traffic lights, the 36 pt sidebar button, and its 10 pt trailing gap. In full screen too:
    /// the traffic lights come down with the menu bar, onto the bar.
    static let hiddenSidebarLeadingInset: CGFloat = 134

    let canGoBack: Bool
    let canGoForward: Bool
    let goBack: () -> Void
    let goForward: () -> Void
    let showsSidebar: Bool
    let showSidebar: () -> Void
    @Binding var showsUpNext: Bool
    /// Where the cover flies between the bar and Now Playing.
    let cover: Namespace.ID
    @AppStorage("playerStyle") private var style = PlayerStyle.toolbar
    @Environment(\.showsNowPlaying) private var showsNowPlaying

    var body: some View {
        HStack(spacing: 0) {
            if !showsSidebar {
                let inset = Self.hiddenSidebarLeadingInset
                if showsNowPlaying?.wrappedValue == true {
                    Color.clear.frame(width: inset)
                } else {
                    SidebarToggle(action: showSidebar)
                        .padding(.leading, inset - SidebarToggle.size - 10)
                        .padding(.trailing, 10)
                        .layoutPriority(1)
                }
            }
            controls
        }
        .labelStyle(.iconOnly)
        .frame(height: WindowChrome.toolbarHeight)
    }

    private var controls: some View {
        GeometryReader { geo in
            let compact = geo.size.width < Self.compactThreshold
            HStack(spacing: 0) {
                GlassGroup {
                    Button("Back", systemImage: "chevron.left", action: goBack)
                        .disabled(!canGoBack)
                        .keyboardShortcut("[")
                    Button("Forward", systemImage: "chevron.right", action: goForward)
                        .disabled(!canGoForward)
                        .keyboardShortcut("]")
                }
                Spacer(minLength: 10)
                    .frame(maxHeight: .infinity)
                    .overlay { Color.clear.titleBarArea() }
                // The sidebar style's player card hides with the sidebar: the bar has the player meanwhile.
                if style == .toolbar || (style == .sidebar && !showsSidebar) {
                    HStack(spacing: 10) {
                        GlassGroup { TransportButtons(playSize: 18, compact: compact) }
                        NowPlayingLCD(cover: cover)
                            .layoutPriority(1)
                        GlassGroup { PlayerExtras(showsUpNext: $showsUpNext, compact: compact) }
                    }
                    .layoutPriority(1)   // full song display before the spacers either side
                    Spacer(minLength: 10)
                        .frame(maxHeight: .infinity)
                        .overlay { Color.clear.titleBarArea() }
                }
                AccountButton()
                    .buttonStyle(GlyphButtonStyle(size: 36, onGlass: true))
            }
            .frame(width: geo.size.width, height: geo.size.height)
        }
    }
}

/// The way back to a sidebar that's hidden, in the bar after the window's buttons. Hiding it is View › Hide Sidebar.
struct SidebarToggle: View {
    static let size: CGFloat = 36
    let action: () -> Void

    var body: some View {
        Button("Show Sidebar", systemImage: "sidebar.left", action: action)
            .labelStyle(.iconOnly)
            .buttonStyle(GlyphButtonStyle(size: Self.size, onGlass: true))
            .foregroundStyle(.primary)
            .help("Show Sidebar (⌃⌘S)")
    }
}

/// Buttons sharing one glass capsule, as in the toolbar.
struct GlassGroup<Content: View>: View {
    @ViewBuilder let content: Content

    var body: some View {
        HStack(spacing: 0) { content }
            .buttonStyle(GlyphButtonStyle())
            .toggleStyle(GlyphToggleStyle())
            .labelStyle(.iconOnly)
            .padding(4)
            .modifier(PlayerSurface(cornerRadius: 20))
    }
}

/// A round icon button: a soft circle or pill under the pointer, a little smaller while pressed; on a
/// glass circle of its own when it stands alone (Sign In).
struct GlyphButtonStyle: ButtonStyle {
    var size: CGFloat = 32
    var width: CGFloat?
    var onGlass = false

    func makeBody(configuration: Configuration) -> some View {
        Glyph(configuration: configuration, size: size, width: width ?? size, onGlass: onGlass)
    }

    private struct Glyph: View {
        let configuration: Configuration
        let size: CGFloat
        let width: CGFloat
        let onGlass: Bool
        @State private var hovering = false
        @Environment(\.isEnabled) private var isEnabled

        var body: some View {
            configuration.label
                .frame(minWidth: width, minHeight: size)
                .background(hovering && isEnabled ? AnyShapeStyle(.fill.quaternary) : AnyShapeStyle(.clear),
                            in: .capsule)
                .background {
                    if onGlass { Color.clear.modifier(PlayerSurface(cornerRadius: size / 2)) }
                }
                .opacity(isEnabled ? 1 : 0.4)
                .scaleEffect(configuration.isPressed ? 0.92 : 1)
                .animation(.snappy(duration: 0.25), value: configuration.isPressed)
                .contentShape(.capsule)
                .pointingHand()
                .onHover { hovering = $0 }
        }
    }
}

/// An on/off icon button (Shuffle, Repeat, Up Next): the accent colour while on.
struct GlyphToggleStyle: ToggleStyle {
    func makeBody(configuration: Configuration) -> some View {
        Button { configuration.isOn.toggle() } label: {
            configuration.label
                .foregroundStyle(configuration.isOn ? AnyShapeStyle(.tint) : AnyShapeStyle(.primary))
        }
        .accessibilityAddTraits(configuration.isOn ? .isSelected : [])
    }
}

/// A row button (sidebar, menus): a soft fill when chosen, a lighter one under the pointer.
struct RowButtonStyle: ButtonStyle {
    var isSelected = false

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .modifier(RowHighlight(isCurrent: isSelected, cornerRadius: 10))
            .opacity(configuration.isPressed ? 0.8 : 1)
    }
}
