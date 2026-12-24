import Foundation
import Synchronization

/// The Keychain's sessions, read and written in order and off the main thread and the request path: either can wait on
/// macOS asking whether Echium may use its own item, and nothing else should wait with it.
final class SavedSessions: Sendable {
    static let shared = SavedSessions(settings: .standard, read: { try Keychain.string(for: $0) },
                                      write: { Keychain.set($0, for: $1) })
    /// The keys signed out of whose session isn't deleted yet, in the settings.
    static let undeleted = "sessionsToDelete"

    private let queue = DispatchQueue(label: "echium.keychain", qos: .utility)
    private let read: @Sendable (_ key: String) throws -> String?
    private let write: @Sendable (_ cookies: String?, _ key: String) -> Bool
    nonisolated(unsafe) private let settings: UserDefaults?   // safe from any thread, by its documentation
    private struct State {
        /// Signed out of. An answer still on its way as that happens brings new cookies, which would put the session
        /// back in the Keychain. A key is never used again: a new sign-in gets its own.
        var forgotten: Set<String> = []
        /// Each key's latest `writer`.
        var writers: [String: UUID] = [:]
    }
    private let state = Mutex(State())

    /// Deletes what an earlier launch couldn't: Echium quit first, or the Keychain was locked. Nothing else knows of it
    /// any more, so it would stay for good.
    init(settings: UserDefaults? = nil, read: @escaping @Sendable (_ key: String) throws -> String? = { _ in nil },
         write: @escaping @Sendable (_ cookies: String?, _ key: String) -> Bool) {
        self.settings = settings
        self.read = read
        self.write = write
        (settings?.stringArray(forKey: Self.undeleted) ?? []).forEach(forget)
    }

    /// What's saved under `key`, with every change asked for so far; nil when there's nothing, or it's signed out of.
    /// This build's own only: the dev build signs in on its own. A copy of the released app's session ended within
    /// hours, most likely as the two apps each refreshed one Google session's cookies.
    func cookies(for key: String) async throws -> String? {
        try await withCheckedThrowingContinuation { done in
            queue.async { [self] in
                done.resume(with: Result { isForgotten(key) ? nil : try read(key) })
            }
        }
    }

    func save(_ cookies: String, as key: String) {
        queue.async { [self] in
            guard !isForgotten(key) else { return }
            if !write(cookies, key) { log("keychain: couldn't save the session") }
        }
    }

    /// Saves the changes of the session now in use. The one before it, of the same account as another channel, can
    /// still have an answer on its way: its cookies are older, and no longer saved.
    func writer(for key: String) -> @Sendable (_ cookies: String) -> Void {
        let id = UUID()
        state.withLock { $0.writers[key] = id }
        return { [self] cookies in
            if state.withLock({ $0.writers[key] == id }) { save(cookies, as: key) }
        }
    }

    func forget(_ key: String) {
        state.withLock { state in
            state.forgotten.insert(key)
            setUndeleted { $0.union([key]) }
        }
        queue.async { [self] in
            guard write(nil, key) else { return log("keychain: couldn't delete a session, trying at the next launch") }
            state.withLock { _ in setUndeleted { $0.subtracting([key]) } }
        }
    }

    private func log(_ line: String) { Task { @MainActor in devLog(line) } }

    private func isForgotten(_ key: String) -> Bool { state.withLock { $0.forgotten.contains(key) } }

    /// Only with `state` locked.
    private func setUndeleted(_ change: (Set<String>) -> Set<String>) {
        guard let settings else { return }
        let keys = change(Set(settings.stringArray(forKey: Self.undeleted) ?? []))
        settings.set(keys.isEmpty ? nil : keys.sorted(), forKey: Self.undeleted)
    }

    /// Once everything asked for so far has been written.
    func settle() async { await withCheckedContinuation { done in queue.async { done.resume() } } }
}
