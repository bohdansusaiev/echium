import Foundation
import YTMKit

/// How far podcast episodes were heard (`EpisodeProgress`).
extension AppDatabase {
    func episodes(for account: String) throws -> [EpisodeProgress.Heard] {
        try rows("SELECT item, seconds, duration, played, heard_at FROM episode WHERE account = ?", [.text(account)])
            .compactMap { row in
                guard let track = try? JSONDecoder().decode(Track.self, from: Data((row[0].text ?? "").utf8)) else {
                    return nil
                }
                return .init(track: track, seconds: row[1].double ?? 0, duration: row[2].double ?? 0,
                             isPlayed: row[3].int == 1, at: Date(timeIntervalSince1970: row[4].double ?? 0))
            }
    }

    /// Puts it in, and lets the ones heard longest ago past `limit` go.
    func saveEpisode(_ heard: EpisodeProgress.Heard, for account: String, keeping limit: Int) throws {
        let item = String(bytes: try JSONEncoder().encode(heard.track), encoding: .utf8) ?? ""
        try transaction {
            try run("""
                INSERT OR REPLACE INTO episode (account, id, item, seconds, duration, played, heard_at)
                VALUES (?, ?, ?, ?, ?, ?, ?)
                """, [.text(account), .text(heard.track.videoID), .text(item), .double(heard.seconds),
                      .double(heard.duration), .int(heard.isPlayed ? 1 : 0), .double(heard.at.timeIntervalSince1970)])
            try run("""
                DELETE FROM episode WHERE account = ?1 AND id NOT IN
                (SELECT id FROM episode WHERE account = ?1 ORDER BY heard_at DESC LIMIT ?2)
                """, [.text(account), .int(Int64(limit))])
        }
    }
}
