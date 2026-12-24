import Foundation
import Security
import Synchronization
import Testing
@testable import Echium

/// The sessions in the Keychain, on a pretend one.
struct SavedSessionsTests {
    /// A Keychain that wouldn't delete a session was taken at its word, and the session stayed there for good.
    @Test func aSessionThatCouldntBeDeletedIsAtTheNextLaunch() async throws {
        let name = "echium-tests-\(UUID().uuidString)", settings = try #require(UserDefaults(suiteName: name))
        defer { settings.removePersistentDomain(forName: name) }
        let keychain = Pretend(["a": "one"])
        keychain.isLocked.withLock { $0 = true }
        let first = keychain.sessions(settings)
        first.forget("a")
        await first.settle()
        #expect(keychain.items.withLock { $0 } == ["a": "one"])

        #expect(try await keychain.sessions(settings).cookies(for: "a") == nil, "signed out of, though it's still there")
        keychain.isLocked.withLock { $0 = false }
        await keychain.sessions(settings).settle()
        #expect(keychain.items.withLock { $0 }.isEmpty)
        #expect(settings.object(forKey: SavedSessions.undeleted) == nil)
    }

    @Test func onlyADeletedSessionIsGone() {
        #expect(Keychain.isGone(errSecSuccess) && Keychain.isGone(errSecItemNotFound))
        #expect(!Keychain.isGone(errSecInteractionNotAllowed) && !Keychain.isGone(errSecAuthFailed))
    }

    /// Switching channel read the Keychain before the last change to the session was in it.
    @Test func aReadHasTheChangesBeforeIt() async throws {
        let keychain = Pretend(["a": "old"]), sessions = keychain.sessions(nil)
        sessions.save("new", as: "a")
        #expect(try await sessions.cookies(for: "a") == "new")
    }

    /// The channel switched from still had an answer on its way, which put its older cookies back.
    @Test func theSessionBeforeNoLongerSaves() async throws {
        let keychain = Pretend([:]), sessions = keychain.sessions(nil)
        let before = sessions.writer(for: "a"), now = sessions.writer(for: "a"), other = sessions.writer(for: "b")
        now("new")
        other("b's")
        before("old")
        await sessions.settle()
        #expect(keychain.items.withLock { $0 } == ["a": "new", "b": "b's"])
    }

    private final class Pretend: Sendable {
        let items: Mutex<[String: String]>
        let isLocked = Mutex(false)

        init(_ items: [String: String]) { self.items = Mutex(items) }

        func sessions(_ settings: UserDefaults?) -> SavedSessions {
            SavedSessions(settings: settings, read: { key in self.items.withLock { $0[key] } }, write: { cookies, key in
                guard !self.isLocked.withLock({ $0 }) else { return false }
                Thread.sleep(forTimeInterval: 0.02)   // as the real one, not at once
                self.items.withLock { $0[key] = cookies }
                return true
            })
        }
    }
}
