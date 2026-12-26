import SwiftUI
import YTMKit

/// The sidebar: a glass panel inset from the window's edges, holding the window's own close,
/// minimise and zoom buttons, and the pages.
struct Sidebar: View {
    @Binding var selection: SidebarItem
    /// Home's row: its page, with nothing searched for.
    let openHome: () -> Void
    let cover: Namespace.ID
    @Binding var showsUpNext: Bool
    /// Full screen: what's in it moves down for the window's buttons, its glass staying at the top. Nil while it
    /// floats: then it all moves, from outside.
    var reveal: FullScreenReveal?
    @Environment(\.sidebarRowSize) private var rowSize
    @Environment(\.appearsActive) private var appearsActive
    @Environment(Account.self) private var account
    @AppStorage("playerStyle") private var style = PlayerStyle.standard
    @AppStorage("sidebarShowsPlaylists") private var showsPlaylists = true
    @AppStorage(HiddenSidebarEntries.key) private var hidden = HiddenSidebarEntries.standard
    @Environment(Downloads.self) private var downloads
    @Environment(Player.self) private var player
    @Environment(\.signIn) private var signIn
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
                .background {   // to the sidebar's edges
                    Color.clear.titleBarArea().padding(EdgeInsets(top: -14, leading: -10, bottom: 0, trailing: -10))
                }
                .zIndex(1)   // over the rows' scroll view, which reaches up to the window's top and took the presses
            ScrollView {
                // Only the playlists are lazy, in a stack of their own, where every row is as tall as the next. With
                // the headings among them SwiftUI guessed the height, and changed its guess every frame: the end of
                // the list kept moving away, at 50% CPU.
                VStack(alignment: .leading, spacing: 2) {
                    row(.home, Text("Home"), "house", action: openHome)
                    row(.explore, Text("Explore"), SidebarIcon.compass)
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
            VStack(spacing: 6) {
                UpdateButton(isRow: true)
                if style == .sidebar { SidebarPlayerCard(cover: cover, showsUpNext: $showsUpNext) }
                AccountButton(isRow: true)
            }
            .padding(.top, 6)
        }
        .padding(.horizontal, 10)
        .padding(.top, 14)
        .padding(.bottom, 10)
        .frame(maxHeight: .infinity, alignment: .top)
        .followsMenuBar(reveal)
        .modifier(SidebarSurface())
        .confirmsDeletion(of: doomed, isPresented: $confirmingDelete) { gone in
            if selection == .collection(gone.browseID) { selection = .home }
        }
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
        let selected = selection.sharedPage == item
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
        .modifier(FocusedByKeyboardAlone())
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
            Button("Sign In…") { signIn?.wrappedValue = .before }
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
    /// The middle of the window's buttons.
    static let buttonsLine: CGFloat = 26
    /// The clear strip over a page, which moves the window as a title bar would; the whole bar while the sidebar's
    /// hidden, as the window's buttons are over the page then.
    static let stripHeight: CGFloat = 28
    /// From the window's top to a page's own, under the strip.
    static let pageTop: CGFloat = stripHeight + panelGap
    static let sideInset: CGFloat = 16
    static let panelWidth: CGFloat = 304
    /// Up Next's and Now Playing's panels, and the sidebar's: they sit just inside the window's corners, which
    /// macOS 26 rounds far more than macOS 15 does (10 pt), and macOS 27 less again.
    static let panelCornerRadius: CGFloat =
        if #available(macOS 27, *) { 14 } else if #available(macOS 26, *) { 24 } else { 10 }
    /// macOS 27's sidebars reach the window's edges; macOS 26's float inside them.
    static let sidebarFloats = if #available(macOS 27, *) { false } else { true }
    /// How far inside the window's edges they float.
    static let sidebarInset: CGFloat = sidebarFloats ? 8 : 0
    static let sidebarCornerRadius: CGFloat = if #available(macOS 26, *) { 22 } else { 10 }
}

/// What's over the page: nothing but a strip to move the window by (a double-click zooms), Back on a page opened from
/// another, and while the sidebar's hidden the way back to it and what's at its bottom.
struct TopBar: View {
    /// Room for the traffic lights, the 36 pt sidebar button, and its 10 pt trailing gap. In full screen too:
    /// the traffic lights come down with the menu bar, onto the bar.
    static let hiddenSidebarLeadingInset: CGFloat = 134

    /// Nil where the page needs none.
    let goBack: (() -> Void)?
    let showsSidebar: Bool
    let showSidebar: () -> Void
    /// Home's search field is on this line and has its own.
    let movesWindow: Bool
    @Environment(\.showsNowPlaying) private var showsNowPlaying

    var body: some View {
        HStack(spacing: 10) {
            if !showsSidebar { sidebarToggle }
            if let goBack {
                Button("Back", systemImage: "chevron.left", action: goBack)
                    .help("Back (⌘[)")
                    .transition(.opacity)
            }
            Spacer(minLength: 0)
            if !showsSidebar {
                UpdateButton(isRow: false)
                AccountButton(isRow: false)
            }
        }
        .buttonStyle(GlyphButtonStyle(size: 36, onGlass: true))
        .labelStyle(.iconOnly)
        .frame(height: WindowChrome.toolbarHeight)
        .padding(.top, WindowChrome.topInset)
        .frame(height: showsSidebar ? WindowChrome.stripHeight : nil, alignment: .top)
        .background { if movesWindow { Color.clear.titleBarArea() } }
    }

    /// After the window's buttons; its room stays while Now Playing covers it.
    @ViewBuilder private var sidebarToggle: some View {
        let inset = Self.hiddenSidebarLeadingInset
        if showsNowPlaying?.wrappedValue == true {
            Color.clear.frame(width: inset - 10)
        } else {
            SidebarToggle(action: showSidebar)
                .padding(.leading, inset - SidebarToggle.size - 10)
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

/// Buttons sharing one glass capsule, as in a toolbar.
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
