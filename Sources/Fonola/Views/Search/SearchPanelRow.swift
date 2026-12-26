import SwiftUI
import YTMKit

/// A row of the search panel: a cover or a symbol, and a name. Under the pointer, or reached with the arrow keys, its
/// cover has Play, and a recent search its ×.
struct SearchPanelRow: View {
    let row: SearchMenu.Row
    let typed: String
    let isPicked: Bool
    let choose: () -> Void
    let remove: (RecentSearch) -> Void
    @State private var hovering = false
    /// The queue Play started from here: while it plays, the button is Pause.
    @State private var started: QueueItem.ID?
    @Environment(Player.self) private var player
    @Environment(Account.self) private var account
    @Environment(\.page) private var page
    @Environment(\.colorScheme) private var colorScheme
    @AppStorage("accent") private var accent = AccentChoice.standard

    private var isActive: Bool { hovering || isPicked }

    private var isCurrent: Bool {
        if let track = row.item?.track { return player.current?.videoID == track.videoID }
        return started != nil && player.queue.first?.id == started
    }

    var body: some View {
        HStack(spacing: 0) {
            Button(action: choose) {
                HStack(spacing: SearchPanel.gap) {
                    picture.frame(width: SearchPanel.picture, height: SearchPanel.picture)
                    VStack(alignment: .leading, spacing: 1) {
                        name.foregroundStyle(isCurrent ? AnyShapeStyle(accent.accessibleText(for: colorScheme))
                                             : AnyShapeStyle(.primary))
                        if let detail { Text(verbatim: detail).font(.callout).foregroundStyle(.secondary) }
                    }
                    .lineLimit(1)
                    Spacer(minLength: 0)
                }
                .padding(.leading, SearchPanel.inset - 8)
                .frame(maxHeight: .infinity)
                .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .accessibilityAddTraits(isPicked ? .isSelected : [])
            .accessibilityActions { if plays { Button("Play", action: play) } }
            .overlay(alignment: .leading) { playButton }
            if let recent = row.recent {
                Button("Remove \(recent.name)", systemImage: "xmark") { remove(recent) }
                    .labelStyle(.iconOnly)
                    .font(.system(size: 10, weight: .semibold))
                    .buttonStyle(GlyphButtonStyle(size: SearchPanel.removeSize))
                    // Clear, not gone: VoiceOver finds it on every row.
                    .foregroundStyle(isActive ? AnyShapeStyle(.secondary) : AnyShapeStyle(.clear))
                    .help("Remove")
                    .padding(.trailing, SearchPanel.removeInset - 8)
            }
        }
        .background(isActive ? AnyShapeStyle(.fill.tertiary) : AnyShapeStyle(.clear), in: .rect(cornerRadius: 10))
        .onHover { hovering = $0 }
    }

    // MARK: What it says

    private var name: Text {
        switch row {
        case .recent(let search): Text(verbatim: search.name).fontWeight(row.item == nil ? .regular : .medium)
        case .search(let words, _): bold(words)
        case .hit(let item, _, _): bold(item.title).fontWeight(.medium)
        case .link(let target, let action):
            Text(verbatim: isMain(action, of: target) ? target.item.title : action.title).fontWeight(.medium)
        case .readingLink: Text("Looking up the link…").foregroundStyle(.secondary)
        case .failure(let why, _): Text(verbatim: why).fontWeight(.medium)
        }
    }

    /// `words` with what's typed in bold.
    private func bold(_ words: String) -> Text {
        var text = AttributedString(words)
        if let range = text.range(of: typed, options: [.caseInsensitive, .diacriticInsensitive]) {
            text[range].inlinePresentationIntent = .stronglyEmphasized
        }
        return Text(text)
    }

    private var detail: String? {
        switch row {
        case .recent(.item(let item)): item.kind
        case .hit(let item, let downloaded, let subscribed):
            item.kind + (subscribed ? " · " + String(localized: "Subscribed") : "") + (downloaded ? " ↓" : "")
        case .link(let target, let action): isMain(action, of: target) ? target.kind : nil
        case .failure: String(localized: "Return searches for the link instead")
        default: nil
        }
    }

    /// A link's first row is the thing itself; the others are what else it can do.
    private func isMain(_ action: LinkAction, of target: LinkTarget) -> Bool { action == target.actions.first }

    @ViewBuilder private var picture: some View {
        switch row {
        case .recent(.item(let item)), .hit(let item, _, _): cover(of: item)
        case .link(let target, let action) where isMain(action, of: target): cover(of: target.item)
        case .link(_, let action): symbol(action.symbol)
        case .recent(.words), .search(_, known: true): symbol("clock")
        case .search: symbol("magnifyingglass")
        case .readingLink: ProgressView().controlSize(.small)
        case .failure: symbol("exclamationmark.triangle")
        }
    }

    private func symbol(_ name: String) -> some View {
        Image(systemName: name).foregroundStyle(.secondary).accessibilityHidden(true)
    }

    private func cover(of item: ShelfItem) -> some View {
        ArtworkView(url: item.thumbnails.url(atLeast: 80), size: .row)
            .frame(width: SearchPanel.picture, height: SearchPanel.picture)
            .clipShape(item.isArtist ? AnyShape(.circle) : AnyShape(.rect(cornerRadius: 5)))
    }

    // MARK: Play

    /// Songs, albums and playlists play from here; an artist only opens, and so does what's only on this Mac.
    private var plays: Bool {
        switch row.item {
        case .track: true
        case .album(let album): !DownloadID.isLocal(album.browseID)
        case .playlist(let list): !DownloadID.isLocal(list.browseID) && !list.browseID.hasPrefix("MPSP")
        default: false
        }
    }

    @ViewBuilder private var playButton: some View {
        if plays, isActive || isCurrent {
            let pauses = isCurrent && player.isPlaying
            Button(pauses ? "Pause" : "Play", systemImage: pauses ? "pause.fill" : "play.fill", action: play)
                .labelStyle(.iconOnly)
                .font(.system(size: 14))
                .foregroundStyle(.white)
                .frame(width: SearchPanel.picture, height: SearchPanel.picture)
                .background(.black.opacity(0.5), in: .rect(cornerRadius: 5))
                .contentShape(.rect)
                .buttonStyle(.plain)
                .pointingHand()
                .padding(.leading, SearchPanel.inset - 8)
                .accessibilityHidden(true)   // the row's own action
        }
    }

    /// Without opening its page, and the list stays: a few can be tried one after another.
    private func play() {
        guard let item = row.item else { return }
        account.searches.add(.item(item))
        if let track = item.track { return TrackActions.play([track], from: track, on: player) }
        if isCurrent { return player.togglePlay() }
        Task {
            do {
                let target: LinkTarget
                switch item {
                case .album(let album): target = try await ytm.open(.album(album.browseID))
                case .playlist(let list): target = try await ytm.open(playlist: list.browseID)
                default: return
                }
                target.perform(.play, on: player) { page?.wrappedValue = $0 }   // an empty one opens
                started = player.queue.first?.id
            } catch {
                account.fail("play \(item.id)", error)
            }
        }
    }
}
