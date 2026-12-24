import SwiftUI
import YTMKit

/// Library › Podcasts: the episodes begun and the newest of the shows followed, then those shows.
struct PodcastsView: View {
    @Environment(Account.self) private var account
    @Environment(Player.self) private var player
    @State private var error: String?
    @State private var hasLoaded = false

    /// Episodes begun, then new ones: enough to choose from with the shows still in reach under them.
    private static let begun = 6, listed = 12

    /// The order they're in when the page opens or loads: a row that jumped up as it began to play would be lost.
    @State private var episodes: [Track] = []

    var body: some View {
        let shows = account.library.sections[.podcasts] ?? []
        SteadyScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Text("Podcasts").font(.largeTitle.bold()).accessibilityAddTraits(.isHeader)
                if !episodes.isEmpty {
                    VStack(alignment: .leading, spacing: 4) {
                        heading("Continue and new").padding(.bottom, 4)
                        ForEach(episodes) {
                            EpisodeRow(episode: $0, episodes: episodes, source: String(localized: "Podcasts"),
                                       namesShow: true)
                        }
                    }
                }
                if !shows.isEmpty {
                    heading("Your shows").padding(.top, episodes.isEmpty ? 0 : 10)
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 142), spacing: 18)], alignment: .leading,
                              spacing: 22) {
                        ForEach(shows) { show in PageLink(item: show) { CardView(item: show) } }
                    }
                }
            }
            .padding(.horizontal, 4)
            .padding(.bottom, 24)
        }
        .pageStatus { status(isEmpty: shows.isEmpty && episodes.isEmpty) }
        .navigationTitle("Podcasts")
        .onAppear(perform: arrange)
        .task(id: account.identity) { await load() }
    }

    private func heading(_ title: LocalizedStringKey) -> some View {
        Text(title).font(.title2.bold()).accessibilityAddTraits(.isHeader)
    }

    @ViewBuilder private func status(isEmpty: Bool) -> some View {
        if !isEmpty {
            EmptyView()
        } else if !account.isSignedIn {
            ContentUnavailableView("Sign in to see your podcasts", systemImage: "person.crop.circle",
                                   description: Text("Use the account button in the toolbar."))
        } else if let error {
            ContentUnavailableView("Couldn't load this page", systemImage: "wifi.exclamationmark",
                                   description: Text(error))
        } else if !hasLoaded {
            ProgressView()
        } else {
            ContentUnavailableView("No podcasts yet", systemImage: "mic",
                                   description: Text("Search for a podcast, open it and choose Follow."))
        }
    }

    private func arrange() {
        let new = account.library.newEpisodes ?? []
        let known = Dictionary(new.map { ($0.videoID, $0) }) { first, _ in first }
        // One that's in both has its date in YouTube Music's.
        let begun = player.episodes.inProgress.prefix(Self.begun).map { known[$0.videoID] ?? $0 }
        episodes = Array((begun + new).uniqued(by: \.id).prefix(Self.listed))
    }

    private func load() async {
        guard account.isSignedIn else { return }
        await account.libraryEditsDone()
        let edits = account.library.edits[.podcasts], owner = account.identity
        async let shows = ytm.libraryItems(.podcasts)
        async let latest = ytm.newEpisodes()
        do {
            let shows = try await shows
            guard !Task.isCancelled, account.identity == owner else { return }
            account.library.replace(.podcasts, with: shows, asOf: edits)
            error = nil
        } catch {
            if !Task.isCancelled { self.error = error.localizedDescription }
        }
        // Without them the shows still have their pages.
        let new = try? await latest
        guard !Task.isCancelled, account.identity == owner else { return }
        if let new { account.library.newEpisodes = new }
        hasLoaded = true
        arrange()
    }
}
