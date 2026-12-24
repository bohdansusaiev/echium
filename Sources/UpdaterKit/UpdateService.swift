import Foundation

/// What Echium may ask of its updater (EchiumUpdater.xpc), which runs outside the sandbox. One request, so there's
/// little to misuse: it can't name a file to write, a program to run or the app to replace.
@objc public protocol UpdateService {
    /// Replaces the app the updater sits in with the one in `archive`, and reopens it once the caller has quit.
    /// `checksum` is the release's `.sha256` file and `signature` the `.sig` made for it. Replies with nil when the new
    /// app is in place, or with why it isn't, for people to read; the old app is then as it was.
    func install(
        archive: FileHandle, checksum: Data, signature: Data, version: String,
        reply: @escaping @Sendable (String?) -> Void
    )
}

/// Why an update was refused. The installed app is as it was after any of them.
public enum UpdateFailure: LocalizedError, Equatable, Sendable {
    case noReleaseKey, notWritable(String), checksumMismatch, notFromEchium, badArchive, wrongApp
    case wrongVersion(String), notNewer(String), needsMacOS(String), badSignature, otherSigner
    case notReplaced(Int32)

    public var errorDescription: String? {
        switch self {
        case .noReleaseKey: "Updates are off in this copy of Echium."
        case .notWritable(let folder): "Echium can't replace itself in \(folder)."
        case .checksumMismatch: "The download didn't match its checksum."
        case .notFromEchium: "The download isn't signed by Echium's developer."
        case .badArchive: "The download didn't contain Echium."
        case .wrongApp: "The download wasn't Echium."
        case .wrongVersion(let found): "The download was v\(found), not the expected version."
        case .notNewer(let found): "The download, v\(found), isn't newer than this Echium."
        case .needsMacOS(let version): "The new version needs macOS \(version)."
        case .badSignature: "The downloaded app's signature is broken."
        case .otherSigner: "The downloaded app was signed by someone else than this Echium."
        case .notReplaced(let code): "Echium couldn't be replaced: \(String(cString: strerror(code)))."
        }
    }
}

public enum ReleaseFiles {
    /// The release's zip for this build: each kind of Mac has its own app (release.yml).
    #if arch(x86_64)
    public static let archive = "Echium-intel.zip"
    #else
    public static let archive = "Echium.zip"
    #endif
    public static let checksum = archive + ".sha256"
    /// An Ed25519 signature of the `.sha256` file, in base64 (scripts/release-key.swift).
    public static let signature = checksum + ".sig"
}

/// Numeric and component-wise ("0.10.0" > "0.9.0", "1.0" == "1.0.0"); a leading "v" is ignored.
public func isNewerVersion(_ candidate: String, than current: String) -> Bool {
    let a = versionComponents(candidate), b = versionComponents(current)
    for i in 0..<max(a.count, b.count) {
        let x = i < a.count ? a[i] : 0, y = i < b.count ? b[i] : 0
        if x != y { return x > y }
    }
    return false
}

private func versionComponents(_ version: String) -> [Int] {
    var s = Substring(version)
    if s.first == "v" || s.first == "V" { s = s.dropFirst() }
    return s.split(separator: ".").map { Int($0.prefix(while: \.isNumber)) ?? 0 }
}
