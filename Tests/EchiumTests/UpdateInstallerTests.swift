import Foundation
import Synchronization
import Testing
@testable import Echium
import UpdaterKit

/// The app's half of an update: which files it fetches, and that the updater gets them as they came. What's checked about
/// them is the updater's (AppReplacerTests).
struct UpdateInstallerTests {
    @Test func theUpdaterGetsTheReleaseThatWasOffered() async throws {
        let handedOver = Mutex<[String]>([])
        let installer = UpdateInstaller(
            download: { url in
                #expect(url.path().contains("/download/v0.2.0/"), "pinned to the version offered")
                return Data(url.lastPathComponent.utf8)
            },
            handOver: { archive, checksum, signature, version in
                let files = [try archive.readToEnd() ?? Data(), checksum, signature]
                handedOver.withLock { $0 = files.map { String(bytes: $0, encoding: .utf8) ?? "?" } + [version] }
            }
        )
        try await installer.install(version: "0.2.0")
        let zip = ReleaseFiles.archive
        #expect(handedOver.withLock { $0 } == [zip, zip + ".sha256", zip + ".sha256.sig", "0.2.0"])
    }

    @Test func aReleaseWithoutASignatureNeverReachesTheUpdater() async {
        let installer = UpdateInstaller(
            download: { url in
                if url.pathExtension == "sig" { throw URLError(.badServerResponse) }
                return Data()
            },
            handOver: { _, _, _, _ in Issue.record("handed over") }
        )
        await #expect(throws: URLError.self) { try await installer.install(version: "0.2.0") }
    }

    /// As in every copy for now: package.sh leaves the updater out until there's a release key.
    @Test func withoutAnUpdaterItFailsRatherThanWaits() async {
        let installer = UpdateInstaller(download: { _ in Data() })
        await #expect(throws: (any Error).self) { try await installer.install(version: "0.2.0") }
    }

    @Test @MainActor func updatesAreOff() {
        #expect(UpdateChecker().currentVersion == nil)
    }
}
