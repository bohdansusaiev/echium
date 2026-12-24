import Foundation
import Observation
import YTMKit

/// How far each podcast episode was heard on this Mac, so it goes on from there and its row says so. Kept in the
/// database, one list per account (and one signed out). An episode never played here has what YouTube Music says of it.
@MainActor @Observable
final class EpisodeProgress {
    struct Heard: Equatable {
        /// For the Podcasts page, which lists it without asking YouTube Music.
        var track: Track
        var seconds: Double
        var duration: Double
        var isPlayed: Bool
        var at: Date
    }

    enum State: Equatable {
        case new, played
        /// `left`: seconds to go, where the length is known.
        case started(fraction: Double, left: Double?)
    }

    static let limit = 500
    private(set) var heard: [String: Heard] = [:]
    @ObservationIgnored private var scope = UserDefaults.standard.string(forKey: RecentlyPlayed.scopeKey) ?? ""
    /// Nil in tests: they stay in memory.
    @ObservationIgnored private var database: AppDatabase?

    func load(from database: AppDatabase) {
        self.database = database
        reload()
    }

    /// Shows `account`'s own.
    func scope(to account: String) {
        guard account != scope else { return }
        scope = account
        reload()
    }

    /// Begun and not finished, the last one heard first.
    var inProgress: [Track] {
        heard.values.filter { !$0.isPlayed && $0.seconds >= Self.begun }.sorted { $0.at > $1.at }.map(\.track)
    }

    func state(of track: Track) -> State {
        if let heard = heard[track.videoID] {
            if heard.isPlayed { return .played }
            guard heard.seconds >= Self.begun, heard.duration > 0 else { return .new }
            return .started(fraction: min(1, heard.seconds / heard.duration), left: heard.duration - heard.seconds)
        }
        guard let fraction = track.playedFraction, fraction >= 0.01 else { return .new }
        return fraction >= 0.97 ? .played
            : .started(fraction: fraction, left: track.duration.map { $0 * (1 - fraction) })
    }

    /// Where the episode goes on; 0 for a new one, or one heard to its end.
    func resumePoint(of item: QueueItem) -> Double {
        guard item.isEpisode == true else { return 0 }
        if let heard = heard[item.videoID] { return heard.isPlayed || heard.seconds < Self.begun ? 0 : heard.seconds }
        guard let fraction = item.playedFraction, (0.01..<0.97).contains(fraction) else { return 0 }
        return (item.duration ?? 0) * fraction
    }

    /// The playhead was at `seconds` of `duration`.
    func note(_ item: QueueItem, at seconds: Double, of duration: Double, now: Date = .now) {
        guard item.isEpisode == true, duration > 0, seconds >= Self.begun || heard[item.videoID] != nil else { return }
        keep(Heard(track: heard[item.videoID]?.track ?? Track(item), seconds: seconds, duration: duration,
                   isPlayed: seconds >= duration - min(30, duration * 0.05), at: now))
    }

    /// Mark as Played, or as Unplayed: it starts from the beginning then.
    func mark(_ track: Track, played: Bool, now: Date = .now) {
        keep(Heard(track: track, seconds: 0, duration: track.duration ?? 0, isPlayed: played, at: now))
    }

    /// Less than this wasn't listening.
    private static let begun: Double = 5

    private func keep(_ new: Heard) {
        heard[new.track.videoID] = new
        do { try database?.saveEpisode(new, for: scope, keeping: Self.limit) } catch { devLog("database: \(error)") }
    }

    private func reload() {
        guard let database else { return heard = [:] }
        do {
            heard = Dictionary(try database.episodes(for: scope).map { ($0.track.videoID, $0) }) { $1 }
        } catch {
            devLog("database: \(error)")
        }
    }
}
