import Foundation
import Observation
import YTMKit

/// What the search panel lists for the words typed: the best match, a few searches, what's on this Mac and YouTube
/// Music's; for a pasted YouTube link, what it is and what it offers.
@MainActor @Observable final class SearchMenu {
    struct Section: Equatable {
        var title: String?
        var rows: [Row]
    }

    enum Row: Hashable, Identifiable {
        /// One of the recent searches, under the empty field.
        case recent(RecentSearch)
        /// Words to search for; `known` ones were searched for before.
        case search(String, known: Bool)
        case hit(ShelfItem, downloaded: Bool = false, subscribed: Bool = false)
        /// A pasted link: one of what it offers.
        case link(LinkTarget, LinkAction)
        case readingLink
        /// Why a link won't play. Chosen, it searches for the link instead.
        case failure(String, typed: String)

        /// The same for the same thing in whatever section, so that a row glides to its new place.
        var id: String {
            switch self {
            case .recent(.words(let words)), .search(let words, _): "words " + words.lowercased()
            case .recent(.item(let item)), .hit(let item, _, _): item.id
            case .link(_, let action): "link \(action)"
            case .readingLink: "reading"
            case .failure: "failure"
            }
        }

        /// The album, song, artist or playlist it's for.
        var item: ShelfItem? {
            switch self {
            case .recent(.item(let item)), .hit(let item, _, _): item
            default: nil
            }
        }

        /// The recent search it can be removed as.
        var recent: RecentSearch? {
            switch self {
            case .recent(let search): search
            case .search(let words, known: true): .words(words)
            default: nil
            }
        }
    }

    private(set) var sections: [Section] = []
    /// YouTube Music's answer is still to come.
    private(set) var isWaiting = false
    @ObservationIgnored private var lookup: Task<Void, Never>?
    /// YouTube Music's last answer: what of it still fits the next letter stays until the new one comes.
    @ObservationIgnored private var answer = SearchSuggestions(queries: [], hits: [])
    /// The last link looked up, for Return with no row chosen.
    @ObservationIgnored private(set) var lastLink: (text: String, target: LinkTarget)?

    /// The recent searches stay for the first letter until there's something for it: the list never blinks.
    func keep(_ shown: [Section]) { sections = shown }

    func close() {
        lookup?.cancel()
        (sections, isWaiting) = ([], false)
    }

    /// Looks for what's typed: this Mac's own at once, YouTube Music's a moment after the last letter.
    func look(for text: String, in context: SearchContext, recent: [String], subscribed: Set<String>,
              localHits: @escaping @MainActor (String) async -> [MusicHit]) {
        lookup?.cancel()
        let typed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !typed.isEmpty else { return close() }
        if let link = YouTubeLink(typed) { return read(link, typed: typed) }
        let online = Self.allowsOnline(context)
        isWaiting = online
        lookup = Task {
            let local = Array(await localHits(typed).prefix(online ? 4 : 5))
            guard !Task.isCancelled else { return }
            @MainActor func show(isFinal: Bool) {
                let found = Self.sections(for: typed, in: context, recent: recent, local: local, answer: answer,
                                          subscribed: subscribed, isFinal: isFinal)
                isWaiting = !isFinal
                if isFinal || !found.isEmpty { sections = found }   // else what's shown stays until the answer
            }
            guard online else { return show(isFinal: true) }
            answer = SearchSuggestions(queries: answer.queries.filter { $0.localizedStandardContains(typed) },
                                       hits: answer.hits.filter { $0.title.localizedStandardContains(typed) })
            show(isFinal: false)
            try? await Task.sleep(for: .milliseconds(200))
            guard !Task.isCancelled else { return }
            let found = try? await ytm.searchSuggestions(typed)
            guard !Task.isCancelled else { return }
            if let found { answer = found }
            show(isFinal: true)
        }
    }

    private func read(_ link: YouTubeLink, typed: String) {
        isWaiting = false
        let title = String(localized: "From the Link"), search = Section(rows: [.search(typed, known: false)])
        sections = [Section(title: title, rows: [.readingLink]), search]
        lookup = Task {
            do {
                let target = try await ytm.open(link)
                guard !Task.isCancelled else { return }
                lastLink = (typed, target)
                sections = [Section(title: title, rows: target.actions.map { .link(target, $0) }), search]
            } catch {
                guard !Task.isCancelled else { return }
                sections = [Section(title: title, rows: [.failure(linkFailure(error), typed: typed)]), search]
            }
        }
    }

    static func allowsOnline(_ context: SearchContext) -> Bool { context.scope == .everywhere }

    /// Each thing once. Until YouTube Music has answered (`isFinal`), only a sure match is called the best.
    static func sections(for typed: String, in context: SearchContext, recent: [String], local: [MusicHit],
                         answer: SearchSuggestions = SearchSuggestions(queries: [], hits: []),
                         subscribed: Set<String> = [], isFinal: Bool = true) -> [Section] {
        let everywhere = allowsOnline(context), online = everywhere ? answer.hits : []
        let best = everywhere ? best(for: typed, local: local.map(\.item), online: online, isFinal: isFinal) : nil
        func row(_ item: ShelfItem) -> Row {
            var isSubscribed = false
            if case .artist(let artist) = item { isSubscribed = subscribed.contains(artist.browseID) }
            let isDownloaded = local.first { $0.id == item.id }?.downloaded ?? false
            return .hit(item, downloaded: isDownloaded, subscribed: isSubscribed)
        }
        var sections = [Section(title: String(localized: "Best match"), rows: best.map { [row($0)] } ?? [])]

        // Return searches for what's typed: no row for that.
        var words = Set([typed.lowercased()])
        let known = recent.filter { words.insert($0.lowercased()).inserted }.map { Row.search($0, known: true) }
        let fresh = everywhere ? answer.queries.filter { words.insert($0.lowercased()).inserted } : []
        sections.append(Section(title: String(localized: "Searches"),
                                rows: Array((known + fresh.map { .search($0, known: false) }).prefix(2))))

        let rest = local.filter { $0.id != best?.id }.prefix(everywhere ? 3 : 5)
        if everywhere {   // under the same names as the results page has
            for source in SearchScope.local {
                sections.append(Section(title: SearchContext(scope: source).localSectionTitle,
                                        rows: rest.filter { $0.source == source }.map { row($0.item) }))
            }
        } else {
            sections.append(Section(title: context.localSectionTitle, rows: rest.map { row($0.item) }))
        }
        let shown = Set(local.map(\.id) + [best?.id].compactMap(\.self))
        sections.append(Section(title: String(localized: "YouTube Music"),
                                rows: online.uniqued(by: \.id).filter { !shown.contains($0.id) }.prefix(3).map(row)))
        sections.removeAll(where: \.rows.isEmpty)
        return sections.isEmpty && isFinal ? [Section(rows: [.search(typed, known: false)])] : sections
    }

    /// The very name before one that starts so, this Mac's before YouTube Music's; then YouTube Music's first.
    private static func best(for typed: String, local: [ShelfItem], online: [ShelfItem], isFinal: Bool) -> ShelfItem? {
        let options: String.CompareOptions = [.caseInsensitive, .diacriticInsensitive]
        let all = local + online
        return all.first { $0.title.compare(typed, options: options) == .orderedSame }
            ?? all.first { $0.title.range(of: typed, options: options.union(.anchored)) != nil }
            ?? (isFinal ? online.first ?? local.first : nil)
    }
}

extension ShelfItem {
    /// "Artist", "Album • Marsh • 2023", "Song • Marshmello".
    var kind: String {
        switch self {
        case .artist: String(localized: "Artist")
        case .track(let track):
            [track.isVideo ? String(localized: "Video") : String(localized: "Song"), subtitle]
                .filter { !$0.isEmpty }.joined(separator: " • ")
        default: subtitle
        }
    }
}
