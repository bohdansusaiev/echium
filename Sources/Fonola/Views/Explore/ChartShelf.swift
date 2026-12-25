import SwiftUI
import YTMKit

/// Songs as a numbered chart, two across, as the design's Top songs.
struct ChartShelf: View {
    let shelf: Shelf
    /// The page See all opens, where there's one.
    var opens: SidebarItem?
    @Environment(Player.self) private var player
    @Environment(\.page) private var page

    var body: some View {
        let tracks = shelf.items.compactMap(\.track)
        VStack(alignment: .leading, spacing: 6) {
            if let title = shelf.title {
                HStack(alignment: .bottom) {
                    Text(title).font(.title.bold()).accessibilityAddTraits(.isHeader)
                    Spacer()
                    if let opens {
                        Button { page?.wrappedValue = opens } label: {
                            Text("See all").font(.callout.weight(.semibold)).padding(.horizontal, 12)
                        }
                        .buttonStyle(GlyphButtonStyle(size: 28, onGlass: true))
                    }
                }
            }
            LazyVGrid(columns: [GridItem(.flexible(), spacing: 24), GridItem(.flexible())], spacing: 0) {
                ForEach(Array(tracks.enumerated()), id: \.element.id) { n, track in
                    Button { play(track, in: tracks) } label: {
                        HStack(spacing: 6) {
                            Text(n + 1, format: .number)
                                .fontWeight(.bold)
                                .monospacedDigit()
                                .foregroundStyle(.secondary)
                                .frame(width: 24, alignment: .trailing)
                            TrackRow(track: track)
                        }
                    }
                    .buttonStyle(.plain)
                    .modifier(TrackActions(tracks: tracks, start: track))
                    .geometryGroup()   // as SongTableRow: a list in the page's own lazy stack
                }
            }
        }
    }

    private func play(_ track: Track, in tracks: [Track]) {
        TrackActions.play(tracks, from: track, on: player, source: shelf.title)
    }
}
