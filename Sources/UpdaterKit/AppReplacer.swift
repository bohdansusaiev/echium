import CryptoKit
import Foundation

/// Replaces the installed app with a release, after checking everything about it itself: this runs outside the
/// sandbox (FonolaUpdater), so whoever asks isn't trusted. The release has to be signed with Fonola's own key. That
/// comes first, so nothing a stranger made is ever unpacked. An ad-hoc signature says nothing of who made an app.
public struct AppReplacer {
    public let installed: URL
    /// The Ed25519 public key releases are signed with, in base64. Without one, every update is refused.
    public let releaseKey: String?
    /// Makes two folders trade places, returning 0 or the error. Tests make it fail.
    var swap: (URL, URL) -> Int32 = AppReplacer.exchange

    /// No Fonola is near this: a caller can't fill the disk.
    private static let largestArchive = 500_000_000

    public init(installed: URL, releaseKey: String?) {
        self.installed = installed
        self.releaseKey = releaseKey
    }

    /// On any failure the installed app is as it was.
    public func replace(with archive: FileHandle, checksum: Data, signature: Data, version: String) throws {
        guard let releaseKey, let keyData = Data(base64Encoded: releaseKey),
              let key = try? Curve25519.Signing.PublicKey(rawRepresentation: keyData)
        else { throw UpdateFailure.noReleaseKey }
        guard let signatureData = Data(base64Encoded: signature, options: .ignoreUnknownCharacters),
              key.isValidSignature(signatureData, for: checksum)
        else { throw UpdateFailure.notFromFonola }

        let files = FileManager.default
        let folder = installed.deletingLastPathComponent()
        guard files.isWritableFile(atPath: folder.path), files.isWritableFile(atPath: installed.path) else {
            throw UpdateFailure.notWritable(folder.path)
        }
        // On the app's own volume, so the two can trade places, and out of a sandboxed app's reach.
        let staging = try files.url(for: .itemReplacementDirectory, in: .userDomainMask,
                                    appropriateFor: installed, create: true)
        // After the exchange the old app is in here, kept until the new one is in place.
        defer { try? files.removeItem(at: staging) }

        // Its own copy is what gets checked and unpacked: the caller can still write to the file behind the handle.
        let copy = staging.appending(path: ReleaseFiles.archive)
        guard try Self.copyHashing(archive, to: copy) == Self.expectedHash(in: checksum) else {
            throw UpdateFailure.checksumMismatch
        }
        let unpacked = staging.appending(path: "new")
        try files.createDirectory(at: unpacked, withIntermediateDirectories: false)
        guard Self.unpack(copy, into: unpacked) else { throw UpdateFailure.badArchive }
        let new = try Self.onlyApp(in: unpacked)
        try check(new, offeredAs: version)

        let error = swap(new, installed)
        guard error == 0 else { throw UpdateFailure.notReplaced(error) }
    }

    private func check(_ new: URL, offeredAs version: String) throws {
        guard let info = Self.info(of: new), let old = Self.info(of: installed) else { throw UpdateFailure.badArchive }
        guard let id = old["CFBundleIdentifier"] as? String, info["CFBundleIdentifier"] as? String == id else {
            throw UpdateFailure.wrongApp
        }
        let found = info["CFBundleShortVersionString"] as? String ?? "?"
        guard found == version else { throw UpdateFailure.wrongVersion(found) }
        // An old release is signed as well: going back to one would bring its mended holes back.
        guard let current = old["CFBundleShortVersionString"] as? String, isNewerVersion(found, than: current) else {
            throw UpdateFailure.notNewer(found)
        }
        if let needed = info["LSMinimumSystemVersion"] as? String {
            let mac = ProcessInfo.processInfo.operatingSystemVersion
            guard !isNewerVersion(needed, than: "\(mac.majorVersion).\(mac.minorVersion).\(mac.patchVersion)") else {
                throw UpdateFailure.needsMacOS(needed)
            }
        }
        guard let identity = CodeIdentity(of: new), identity.isIntact() else { throw UpdateFailure.badSignature }
        // An ad-hoc signed app has no signer to compare: its requirement is that one build. The key stands alone then.
        if let current = CodeIdentity(of: installed), current.hasSigner {
            guard let requirement = current.requirement, identity.isIntact(meeting: requirement) else {
                throw UpdateFailure.otherSigner
            }
        }
    }

    /// Copies up to the limit in pieces, returning the copy's SHA-256.
    private static func copyHashing(_ source: FileHandle, to copy: URL) throws -> String {
        try Data().write(to: copy, options: .withoutOverwriting)
        let target = try FileHandle(forWritingTo: copy)
        defer { try? target.close() }
        var hash = SHA256(), size = 0
        while let piece = try source.read(upToCount: 1 << 20), !piece.isEmpty {
            size += piece.count
            guard size <= largestArchive else { throw UpdateFailure.badArchive }
            hash.update(data: piece)
            try target.write(contentsOf: piece)
        }
        return hash.finalize().map { String(format: "%02x", $0) }.joined()
    }

    /// The hash in what `shasum -a 256` wrote, when it's for this Mac's archive: the other one's is signed too.
    private static func expectedHash(in checksum: Data) -> String? {
        let words = String(bytes: checksum, encoding: .utf8)?.split(whereSeparator: \.isWhitespace) ?? []
        guard words.count == 2, words[1] == ReleaseFiles.archive else { return nil }
        return words[0].lowercased()
    }

    private static func unpack(_ archive: URL, into folder: URL) -> Bool {
        let ditto = Process()
        ditto.executableURL = URL(filePath: "/usr/bin/ditto")
        ditto.arguments = ["-x", "-k", archive.path, folder.path]
        ditto.standardOutput = FileHandle.nullDevice
        ditto.standardError = FileHandle.nullDevice
        do { try ditto.run() } catch { return false }
        ditto.waitUntilExit()
        return ditto.terminationStatus == 0
    }

    private static func onlyApp(in folder: URL) throws -> URL {
        let keys: Set<URLResourceKey> = [.isDirectoryKey, .isSymbolicLinkKey]
        let items = try FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: Array(keys))
        guard items.count == 1, let app = items.first, app.pathExtension == "app",
              let values = try? app.resourceValues(forKeys: keys),
              values.isDirectory == true, values.isSymbolicLink != true
        else { throw UpdateFailure.badArchive }
        return app
    }

    /// Read from disk each time: Bundle remembers what it read before.
    static func info(of app: URL) -> [String: Any]? {
        NSDictionary(contentsOf: app.appending(path: "Contents/Info.plist")) as? [String: Any]
    }

    /// One step for the file system: there's never a moment without an app, even if the power goes.
    private static func exchange(_ new: URL, _ installed: URL) -> Int32 {
        renamex_np(new.path, installed.path, UInt32(RENAME_SWAP)) == 0 ? 0 : errno
    }
}
