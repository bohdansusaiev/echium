import Foundation

extension Account {
    /// A library read at sign-in, tried again after `pause` and twice that: YouTube Music now and then answers one
    /// with a 500, and nothing reads the playlists again this launch. Then the alert says why the sidebar is empty.
    func retrying(_ what: String, pause: Duration = .seconds(2), _ read: () async throws -> Void) async {
        for attempt in 1...3 {
            do {
                return try await read()
            } catch {
                if Task.isCancelled { return }
                if attempt == 3 { return fail(what, error) }
                devLog("\(what) failed, trying again: \(error.localizedDescription)")
                try? await Task.sleep(for: pause * attempt)
            }
        }
    }
}
