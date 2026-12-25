import CryptoKit
import Foundation
import Testing
@testable import UpdaterKit

/// What the updater does outside the sandbox, on real (made-up) apps: each test puts an ad-hoc signed "Fonola.app" in a
/// folder of its own and offers it a release signed with a key made for the test. Whatever is wrong with the release,
/// the installed app stays as it was.
struct AppReplacerTests {
    private static let id = "test.fonola-updates.replacer"
    private let key = Curve25519.Signing.PrivateKey()
    private var publicKey: String { key.publicKey.rawRepresentation.base64EncodedString() }

    /// Removed with everything in it when the test ends.
    private final class Folder {
        let url = URL.temporaryDirectory.appending(path: "AppReplacerTests-\(UUID())")
        var apps: URL { url.appending(path: "Applications") }
        var installed: URL { apps.appending(path: "Fonola.app") }

        init() throws { try FileManager.default.createDirectory(at: apps, withIntermediateDirectories: true) }
        deinit { try? FileManager.default.removeItem(at: url) }
    }

    private struct Release {
        var archive: Data
        var checksum: Data
        var signature: Data
    }

    /// A minimal, ad-hoc signed bundle: an Info.plist and a shell-script executable.
    private func makeApp(at app: URL, id: String = id, version: String, needs macOS: String = "15.0",
                         tampered: Bool = false) throws {
        let folder = app.appending(path: "Contents/MacOS")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let info: NSDictionary = [
            "CFBundleIdentifier": id, "CFBundleExecutable": "Fonola", "CFBundleShortVersionString": version,
            "CFBundlePackageType": "APPL", "LSMinimumSystemVersion": macOS
        ]
        try info.write(to: app.appending(path: "Contents/Info.plist"))
        let executable = folder.appending(path: "Fonola")
        try Data("#!/bin/sh\n# \(version)\n".utf8).write(to: executable)
        try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: executable.path)
        try run("/usr/bin/codesign", "--force", "--sign", "-", app.path)
        if tampered { try Data("#!/bin/sh\necho changed\n".utf8).write(to: executable) }
    }

    private func makeFolder(version: String = "0.1.0") throws -> Folder {
        let folder = try Folder()
        try makeApp(at: folder.installed, version: version)
        return folder
    }

    /// The three files of a release, as release.yml and scripts/release-key.swift make them.
    private func release(id: String = id, version: String = "0.2.0", needs macOS: String = "15.0",
                         tampered: Bool = false, name: String = ReleaseFiles.archive) throws -> Release {
        let folder = try Folder()
        try makeApp(at: folder.installed, id: id, version: version, needs: macOS, tampered: tampered)
        return try release(of: folder.installed, name: name)
    }

    private func release(of item: URL, name: String = ReleaseFiles.archive) throws -> Release {
        let zip = item.deletingLastPathComponent().appending(path: "release.zip")
        try run("/usr/bin/ditto", "-c", "-k", "--keepParent", item.path, zip.path)
        return try signed(Data(contentsOf: zip), name: name)
    }

    private func signed(_ archive: Data, name: String = ReleaseFiles.archive) throws -> Release {
        let hash = SHA256.hash(data: archive).map { String(format: "%02x", $0) }.joined()
        let checksum = Data("\(hash)  \(name)\n".utf8)
        let signature = try key.signature(for: checksum).base64EncodedString() + "\n"
        return Release(archive: archive, checksum: checksum, signature: Data(signature.utf8))
    }

    private func install(_ release: Release, as version: String = "0.2.0", over app: URL, key: String?,
                         swap: ((URL, URL) -> Int32)? = nil) throws {
        let folder = try Folder()
        let file = folder.url.appending(path: "download.zip")
        try release.archive.write(to: file)
        var replacer = AppReplacer(installed: app, releaseKey: key)
        if let swap { replacer.swap = swap }
        try replacer.replace(with: FileHandle(forReadingFrom: file), checksum: release.checksum,
                             signature: release.signature, version: version)
    }

    /// The release is refused for `failure`, and the installed app is untouched and alone in its folder.
    private func expectRefusal(_ failure: UpdateFailure, of release: Release, as version: String = "0.2.0",
                               over installed: String = "0.1.0", key: String? = nil,
                               swap: ((URL, URL) -> Int32)? = nil,
                               sourceLocation: SourceLocation = #_sourceLocation) throws {
        let folder = try makeFolder(version: installed)
        #expect(throws: failure, sourceLocation: sourceLocation) {
            try install(release, as: version, over: folder.installed, key: key ?? publicKey, swap: swap)
        }
        #expect(self.version(of: folder.installed) == installed, sourceLocation: sourceLocation)
        #expect(CodeIdentity(of: folder.installed)?.isIntact() == true, sourceLocation: sourceLocation)
        #expect(try contents(folder.apps) == ["Fonola.app"], sourceLocation: sourceLocation)
    }

    private func version(of app: URL) -> String? { AppReplacer.info(of: app)?["CFBundleShortVersionString"] as? String }
    private func contents(_ folder: URL) throws -> [String] {
        try FileManager.default.contentsOfDirectory(atPath: folder.path)
    }

    @discardableResult
    private func run(_ tool: String, _ arguments: String...) throws -> String {
        let process = Process(), output = Pipe()
        process.executableURL = URL(filePath: tool)
        process.arguments = arguments
        process.standardOutput = output
        process.standardError = FileHandle.nullDevice
        try process.run()
        let text = String(bytes: try output.fileHandleForReading.readToEnd() ?? Data(), encoding: .utf8) ?? ""
        process.waitUntilExit()
        guard process.terminationStatus == 0 else { throw CocoaError(.executableLoad) }
        return text
    }

    @Test func installsInPlaceAndLeavesNothingBehind() throws {
        let folder = try makeFolder()
        try install(release(), over: folder.installed, key: publicKey)
        #expect(version(of: folder.installed) == "0.2.0")
        #expect(CodeIdentity(of: folder.installed)?.isIntact() == true)
        #expect(try contents(folder.apps) == ["Fonola.app"])
    }

    @Test func anAppRenamedByItsOwnerKeepsItsName() throws {
        let folder = try makeFolder()
        let renamed = folder.apps.appending(path: "Music.app")
        try FileManager.default.moveItem(at: folder.installed, to: renamed)
        try install(release(), over: renamed, key: publicKey)
        #expect(version(of: renamed) == "0.2.0")
        #expect(try contents(folder.apps) == ["Music.app"])
    }

    @Test func aDownloadThatDoesntMatchItsChecksumIsRefused() throws {
        var damaged = try release()
        damaged.archive[damaged.archive.count / 2] ^= 1
        try expectRefusal(.checksumMismatch, of: damaged)
    }

    @Test func theOtherKindOfMacsArchiveIsRefused() throws {
        try expectRefusal(.checksumMismatch, of: release(name: "Fonola-other.zip"))
    }

    @Test func aReleaseSignedWithAnotherKeyIsRefused() throws {
        let stranger = Curve25519.Signing.PrivateKey().publicKey.rawRepresentation.base64EncodedString()
        try expectRefusal(.notFromFonola, of: release(), key: stranger)
    }

    @Test func aChecksumChangedAfterSigningIsRefused() throws {
        let genuine = try release(), other = try release(version: "0.3.0")
        let swapped = Release(archive: other.archive, checksum: other.checksum, signature: genuine.signature)
        try expectRefusal(.notFromFonola, of: swapped, as: "0.3.0")
    }

    @Test func aMissingSignatureIsRefused() throws {
        var unsigned = try release()
        unsigned.signature = Data()
        try expectRefusal(.notFromFonola, of: unsigned)
    }

    @Test(arguments: ["", "not a key", "AAAA"]) func withoutAKeyEverythingIsRefused(key: String) throws {
        try expectRefusal(.noReleaseKey, of: release(), key: key)
    }

    @Test func anotherAppIsRefused() throws {
        try expectRefusal(.wrongApp, of: release(id: "com.example.other"))
    }

    @Test func anotherVersionThanOfferedIsRefused() throws {
        try expectRefusal(.wrongVersion("0.2.1"), of: release(version: "0.2.1"))
    }

    @Test(arguments: ["0.2.0", "0.3.0", "0.10.0"]) func anOlderOrTheSameVersionIsRefused(installed: String) throws {
        try expectRefusal(.notNewer("0.2.0"), of: release(), over: installed)
    }

    @Test func aVersionForANewerMacOSIsRefused() throws {
        try expectRefusal(.needsMacOS("99.0"), of: release(needs: "99.0"))
    }

    @Test func aTamperedAppIsRefused() throws {
        try expectRefusal(.badSignature, of: release(tampered: true))
    }

    /// Installed: an app whose program Apple signed, as the tests have no certificate. Offered: the same app, newer, ad hoc.
    @Test func anAppFromAnotherSignerIsRefused() throws {
        let folder = try makeFolder()
        let executable = folder.installed.appending(path: "Contents/MacOS/Fonola")
        try FileManager.default.removeItem(at: executable)
        try FileManager.default.copyItem(at: URL(filePath: "/bin/ls"), to: executable)
        #expect(CodeIdentity(of: folder.installed)?.hasSigner == true)
        #expect(throws: UpdateFailure.otherSigner) { try install(release(), over: folder.installed, key: publicKey) }
        #expect(version(of: folder.installed) == "0.1.0")
    }

    @Test func anArchiveOfSomethingElseIsRefused() throws {
        try expectRefusal(.badArchive, of: signed(Data("not a zip".utf8)))
        let folder = try Folder()
        let link = folder.url.appending(path: "Fonola.app")   // out of the updater's folder, to an app anyone can change
        try makeApp(at: folder.installed, version: "0.2.0")
        try FileManager.default.createSymbolicLink(at: link, withDestinationURL: folder.installed)
        let zip = folder.url.appending(path: "link.zip")
        try run("/bin/sh", "-c", "cd \"$1\" && /usr/bin/zip -qy link.zip Fonola.app", "zip", folder.url.path)
        try expectRefusal(.badArchive, of: signed(Data(contentsOf: zip)))
    }

    @Test func aFailedSwapLeavesTheOldApp() throws {
        try expectRefusal(.notReplaced(EPERM), of: release(), swap: { _, _ in EPERM })
    }

    @Test func aFolderItCantWriteToIsReportedNotAttempted() throws {
        let folder = try makeFolder(), files = FileManager.default
        try files.setAttributes([.posixPermissions: 0o555], ofItemAtPath: folder.apps.path)
        defer { try? files.setAttributes([.posixPermissions: 0o755], ofItemAtPath: folder.apps.path) }
        #expect(throws: UpdateFailure.notWritable(folder.apps.path)) {
            try install(release(), over: folder.installed, key: publicKey)
        }
        #expect(version(of: folder.installed) == "0.1.0")
    }

    /// A real disk with no room: a small disk image, the release bigger than what's free on it.
    @Test func aFullDiskLeavesTheOldApp() throws {
        let folder = try Folder()
        let image = folder.url.appending(path: "small.dmg"), disk = folder.url.appending(path: "disk")
        try run("/usr/bin/hdiutil", "create", "-size", "8m", "-fs", "HFS+", "-volname", "FonolaTest", image.path)
        try run("/usr/bin/hdiutil", "attach", "-nobrowse", "-noautoopen", "-mountpoint", disk.path, image.path)
        defer { _ = try? run("/usr/bin/hdiutil", "detach", "-force", disk.path) }
        let installed = disk.appending(path: "Fonola.app")
        try makeApp(at: installed, version: "0.1.0")

        let big = try Folder()
        try makeApp(at: big.installed, version: "0.2.0")
        var noise = SystemRandomNumberGenerator()
        let filler = Data((0..<1_500_000).flatMap { _ in withUnsafeBytes(of: noise.next()) { Array($0) } })
        try FileManager.default.createDirectory(at: big.installed.appending(path: "Contents/Resources"),
                                                withIntermediateDirectories: true)
        try filler.write(to: big.installed.appending(path: "Contents/Resources/filler"))
        try run("/usr/bin/codesign", "--force", "--sign", "-", big.installed.path)
        let error = #expect(throws: (any Error).self) {
            try install(release(of: big.installed), over: installed, key: publicKey)
        }
        let cause = (error as NSError?)?.userInfo[NSUnderlyingErrorKey] as? NSError ?? error as NSError?
        #expect(cause?.code == Int(ENOSPC), "\(String(describing: error))")
        #expect(version(of: installed) == "0.1.0")
        #expect(CodeIdentity(of: installed)?.isIntact() == true)
    }
}
