import Foundation
import Synchronization
import Testing
import YTMKit
@testable import TestSupport
@testable import Echium

extension WindowTests {
    /// Signed out of while macOS was still asking about its Keychain item, an account came back into use, listed nowhere.
    @Test func anAccountSignedOutOfWhileItOpensStaysOut() async throws {
        try await TestWindow.with(FakeYouTube.Library()) { _ in
            let asked = DispatchSemaphore(value: 0), answer = DispatchSemaphore(value: 0)
            let reads = Mutex(0)
            let account = Account(sessions: SavedSessions(read: { _ in
                reads.withLock { $0 += 1 }
                asked.signal()
                answer.wait()
                return "SAPISID=first"
            }, write: { _, _ in true }))
            let first = try #require(account.accounts.first)
            let opening = Task { await account.use(Identity(account: first.id)) }
            while reads.withLock({ $0 }) == 0 { try await Task.sleep(for: .milliseconds(5)) }
            await account.signOut(first.id)
            answer.signal()
            await opening.value
            #expect(account.accounts.isEmpty)
            #expect(account.identity == nil)
            #expect(account.problem == nil)
        }
    }
}
