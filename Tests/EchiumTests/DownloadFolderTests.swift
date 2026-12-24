import Foundation
import Testing
@testable import Echium
@testable import WidgetShared

/// The folder downloads go to, and macOS's permission for it, kept from launch to launch.
struct DownloadFolderTests {
    @Test func aPickedFolderIsUnlockedAtTheNextLaunch() throws {
        let suite = "echium-folder-\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        #expect(DownloadFolder.unlock(in: defaults) == nil)   // none picked: Music/Echium needs no permission
        let folder = URL.temporaryDirectory.appending(path: "echium-\(UUID().uuidString)", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        DownloadFolder.choose(folder, in: defaults)
        let unlocked = try #require(DownloadFolder.unlock(in: defaults))
        defer { unlocked.stopAccessingSecurityScopedResource() }
        #expect(unlocked.resolvingSymlinksInPath().path == folder.resolvingSymlinksInPath().path)
        #expect(defaults.string(forKey: DownloadFolder.key) == folder.path(percentEncoded: false))
    }

    @Test func pathsAreWrittenFromTheRealHome() {
        #expect(DownloadFolder.standard.path == realHome + "/Music/Echium")
        #expect(abbreviatedPath(realHome + "/Music/Echium") == "~/Music/Echium")
        #expect(abbreviatedPath(realHome + "2/Music") == realHome + "2/Music")
        #expect(abbreviatedPath("/Volumes/Songs") == "/Volumes/Songs")
        #expect(DiagnosticLog.redact("saved in \(realHome)/Music/Echium", secrets: []) == "saved in ~/Music/Echium")
    }
}
