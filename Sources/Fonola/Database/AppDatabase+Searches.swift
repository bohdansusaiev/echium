import Foundation
import YTMKit

/// Recent searches, per account, newest first (by rowid). `query` is the name of what was opened, so that a Fonola
/// from before `item` has it as words searched for.
extension AppDatabase {
    func searches(for account: String, limit: Int) throws -> [RecentSearch] {
        try rows("SELECT query, item FROM recent_search WHERE account = ? ORDER BY rowid DESC LIMIT ?",
                 [.text(account), .int(Int64(limit))]).compactMap { row -> RecentSearch? in
            guard let words = row[0].text else { return nil }
            guard row[1].text != nil, let item = try? decode(ShelfItem.self, row[1]) else { return .words(words) }
            return .item(item)
        }
    }

    /// Puts `search` first (once, whatever its case), and lets the oldest past `limit` go.
    func addSearch(_ search: RecentSearch, for account: String, keeping limit: Int) throws {
        try transaction {
            try removeSearch(search, for: account)
            let item: Value = if case .item(let item) = search { try json(item) } else { .null }
            try run("INSERT INTO recent_search (account, query, item) VALUES (?, ?, ?)",
                    [.text(account), .text(search.name), item])
            try run("""
                DELETE FROM recent_search WHERE account = ?1 AND rowid NOT IN
                (SELECT rowid FROM recent_search WHERE account = ?1 ORDER BY rowid DESC LIMIT ?2)
                """, [.text(account), .int(Int64(limit))])
        }
    }

    func removeSearch(_ search: RecentSearch, for account: String) throws {
        // NOCASE folds only ASCII: "BEYONCÉ" is "Beyoncé" here, as in RecentSearches.
        let same = try rows("SELECT query FROM recent_search WHERE account = ?", [.text(account)])
            .compactMap { $0[0].text }.filter { RecentSearch.words($0).isSame(as: search) }
        for old in same {
            try run("DELETE FROM recent_search WHERE account = ? AND query = ?", [.text(account), .text(old)])
        }
    }

    func removeSearches(for account: String) throws {
        try run("DELETE FROM recent_search WHERE account = ?", [.text(account)])
    }
}
