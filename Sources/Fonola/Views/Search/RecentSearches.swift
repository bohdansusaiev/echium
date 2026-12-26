import Foundation
import Observation
import YTMKit

/// Something searched for before: the words, or what was opened or played from what they found.
enum RecentSearch: Hashable, Sendable {
    case words(String)
    case item(ShelfItem)

    var name: String {
        switch self {
        case .words(let words): words
        case .item(let item): item.title
        }
    }

    /// One of a name is enough, whatever its case: Queen the artist takes the place of "queen" typed.
    func isSame(as other: Self) -> Bool { name.caseInsensitiveCompare(other.name) == .orderedSame }
}

/// The last few searches run here, newest first, per account like Recently played. In the database.
@MainActor @Observable
final class RecentSearches {
    static let limit = 8

    private(set) var all: [RecentSearch] = []
    /// The last account's until `Account` knows whose these are (offline it may never), as Recently played.
    @ObservationIgnored private var scope = UserDefaults.standard.string(forKey: RecentlyPlayed.scopeKey) ?? ""
    /// Where they're kept once `load` has read them; until then (tests) they stay in memory.
    @ObservationIgnored private var database: AppDatabase?

    func load(from database: AppDatabase) {
        self.database = database
        reload()
    }

    /// Shows `account`'s own: `Account.recentlyPlayedScope`.
    func scope(to account: String) {
        guard account != scope else { return }
        scope = account
        reload()
    }

    func add(_ words: String) { add(.words(words.trimmingCharacters(in: .whitespaces))) }

    func add(_ search: RecentSearch) {
        guard !search.name.isEmpty else { return }
        all = Array(([search] + all.filter { !$0.isSame(as: search) }).prefix(Self.limit))
        save { try $0.addSearch(search, for: scope, keeping: Self.limit) }
    }

    func remove(_ search: RecentSearch) {
        all.removeAll { $0.isSame(as: search) }
        save { try $0.removeSearch(search, for: scope) }
    }

    func removeAll() {
        all = []
        save { try $0.removeSearches(for: scope) }
    }

    /// The words searched for with `typed` in them.
    func matching(_ typed: String) -> [String] {
        all.compactMap { if case .words(let words) = $0 { words } else { nil } }
            .filter { typed.isEmpty || $0.localizedStandardContains(typed) }
    }

    private func save(_ change: (AppDatabase) throws -> Void) {
        guard let database else { return }
        do { try change(database) } catch { devLog("database: \(error)") }
    }

    private func reload() {
        guard let database else { return all = [] }
        do { all = try database.searches(for: scope, limit: Self.limit) } catch { devLog("database: \(error)") }
    }
}
