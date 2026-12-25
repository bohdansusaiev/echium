import SwiftUI
import YTMKit

/// A podcast's episode in a list: cover, title, its show and date, and how far it was heard. A click plays it from
/// there, the list after it.
struct EpisodeRow: View {
    let episode: Track
    /// The list it plays in.
    let episodes: [Track]
    let source: String
    /// On the show's own page the show isn't named again.
    var namesShow = false
    @Environment(Player.self) private var player
    @Environment(\.playOrigin) private var origin

    static let height: CGFloat = 60

    var body: some View {
        let isCurrent = player.current?.videoID == episode.videoID
        let state = player.episodes.state(of: episode)
        Button(action: play) {
            HStack(spacing: 12) {
                ArtworkView(url: episode.thumbnails.url(atLeast: 88), size: .row)
                    .frame(width: 44, height: 44)
                    .playingBars(isCurrent, isPlaying: player.isPlaying)
                    .clipShape(.rect(cornerRadius: 6))
                VStack(alignment: .leading, spacing: 2) {
                    Text(episode.title)
                        .fontWeight(.medium)
                        .foregroundStyle(isCurrent ? AnyShapeStyle(.tint)
                                         : state == .played ? AnyShapeStyle(.secondary) : AnyShapeStyle(.primary))
                    if !detail.isEmpty { Text(detail).font(.callout).foregroundStyle(.secondary) }
                }
                .lineLimit(1)
                Spacer(minLength: 12)
                DownloadedBadge(videoID: episode.videoID)
                EpisodeState(state: state, duration: episode.duration)
            }
            .padding(.horizontal, 8)
            .frame(height: Self.height)
            .contentShape(.rect)
            .modifier(RowHighlight(isPlaying: isCurrent))
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isButton)
        .songDrag { [episode] }
        .contextMenu { SongMenu(track: episode) }
        .geometryGroup()   // as SongTableRow: a list in the page's own lazy stack
    }

    /// "Night Shift Science · Dec 17": YouTube Music's own note says "11K views • Dec 17".
    private var detail: String {
        let show = namesShow ? episode.artists.map(\.name).joined(separator: ", ") : ""
        let date = episode.note?.components(separatedBy: " • ").last ?? ""
        return [show, date].filter { !$0.isEmpty }.joined(separator: " · ")
    }

    private func play() {
        TrackActions.play(episodes, from: episode, on: player, source: source, origin: origin)
    }
}

/// At an episode's end: its length and a dot while it's new, a bar and the time left once begun, or Played.
private struct EpisodeState: View {
    let state: EpisodeProgress.State
    let duration: Double?

    var body: some View {
        HStack(spacing: 8) {
            switch state {
            case .new:
                Text(duration.map(EpisodeLength.text) ?? "")
                Circle().fill(.tint).frame(width: 7, height: 7).accessibilityLabel("New")
            case .started(let fraction, let left):
                Capsule().fill(.quaternary)
                    .overlay(alignment: .leading) { Capsule().fill(.tint).frame(width: max(4, 56 * fraction)) }
                    .frame(width: 56, height: 4)
                    .accessibilityHidden(true)
                if let left { Text("\(EpisodeLength.text(left)) left") }
            case .played:
                Label("Played", systemImage: "checkmark").labelStyle(.titleAndIcon)
            }
        }
        .font(.callout)
        .monospacedDigit()
        .foregroundStyle(.secondary)
        .lineLimit(1)
        .fixedSize()
    }
}

/// "42 min", "1 hr, 4 min".
enum EpisodeLength {
    static func text(_ seconds: Double) -> String {
        let minutes = max(1, Int((min(max(seconds, 0), 1e9) / 60).rounded()))
        return Duration.seconds(minutes * 60).formatted(.units(allowed: [.hours, .minutes], width: .abbreviated))
    }
}

/// A show's own page under its head: every episode, newest first as YouTube Music has them, or the other way round.
struct EpisodeList: View {
    let episodes: [Track]
    let source: String
    @Binding var oldestFirst: Bool

    var body: some View {
        HStack {
            Text("Episodes").font(.title3.bold()).accessibilityAddTraits(.isHeader)
            Spacer()
            Picker("Sort", selection: $oldestFirst) {
                Text("Newest first").tag(false)
                Text("Oldest first").tag(true)
            }
            .pickerStyle(.menu)
            .labelsHidden()
            .fixedSize()
            .foregroundStyle(.secondary)
        }
        .padding(.horizontal, 8)
        .padding(.top, 8)
        .padding(.bottom, 6)
        LazyVStack(spacing: 0) {
            ForEach(episodes) { EpisodeRow(episode: $0, episodes: episodes, source: source) }
        }
    }
}
