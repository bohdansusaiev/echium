import Foundation
import Testing
@testable import Fonola
@testable import WidgetShared

/// The folder downloads go to, and macOS's permission for it, kept from launch to launch.
struct DownloadFolderTests {
    @Test func aPickedFolderIsUnlockedAtTheNextLaunch() throws {
        let defaults = MemoryDefaults()
        #expect(DownloadFolder.unlock(in: defaults) == nil)   // none picked: Music/Fonola needs no permission
        let folder = URL.temporaryDirectory.appending(path: "fonola-\(UUID().uuidString)", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        DownloadFolder.choose(folder, in: defaults)
        let unlocked = try #require(DownloadFolder.unlock(in: defaults))
        defer { unlocked.stopAccessingSecurityScopedResource() }
        #expect(unlocked.resolvingSymlinksInPath().path == folder.resolvingSymlinksInPath().path)
        #expect(defaults.string(forKey: DownloadFolder.key) == folder.path(percentEncoded: false))
    }

    @Test func pathsAreWrittenFromTheRealHome() {
        #expect(DownloadFolder.standard.path == realHome + "/Music/Fonola")
        #expect(abbreviatedPath(realHome + "/Music/Fonola") == "~/Music/Fonola")
        #expect(abbreviatedPath(realHome + "2/Music") == realHome + "2/Music")
        #expect(abbreviatedPath("/Volumes/Songs") == "/Volumes/Songs")
        #expect(DiagnosticLog.redact("saved in \(realHome)/Music/Fonola", secrets: []) == "saved in ~/Music/Fonola")
    }
}
