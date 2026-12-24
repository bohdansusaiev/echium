import Foundation
import UpdaterKit

/// Fetches a release and hands it to the updater (EchiumUpdater.xpc), which checks it, puts it in this app's place
/// and reopens it. Echium can't do that part: its sandbox keeps it from writing to its own app.
struct UpdateInstaller: Sendable {
    struct Refused: LocalizedError, Equatable {
        let errorDescription: String?
    }

    /// Fetches a release asset. Injected by tests; the app downloads from GitHub.
    var download: @Sendable (URL) async throws -> Data = { url in
        let (data, response) = try await URLSession.shared.data(from: url)
        guard (response as? HTTPURLResponse)?.statusCode == 200 else { throw URLError(.badServerResponse) }
        return data
    }

    /// Gives the archive, its checksum, the checksum's signature and the version to the updater. Injected by tests.
    var handOver: @Sendable (FileHandle, Data, Data, String) async throws -> Void = UpdateInstaller.askUpdater

    /// Pinned to the version the user was offered, not `latest`, so a release landing mid-update can't
    /// swap in something they didn't see the notes for.
    static func assetURL(_ name: String, version: String) -> URL {
        URL(string: "https://github.com/bohdansusaiev/echium/releases/download/v\(version)/\(name)")!
    }

    /// Returns once `version` is in this app's place. On any failure the installed copy is left as it was.
    @concurrent func install(version: String) async throws {
        async let zip = download(Self.assetURL(ReleaseFiles.archive, version: version))
        async let checksum = download(Self.assetURL(ReleaseFiles.checksum, version: version))
        async let signature = download(Self.assetURL(ReleaseFiles.signature, version: version))
        let file = URL.temporaryDirectory.appending(path: "update-\(UUID().uuidString).zip")
        defer { try? FileManager.default.removeItem(at: file) }
        try await zip.write(to: file)
        let archive = try FileHandle(forReadingFrom: file)   // the updater reads it through this, not by its path
        defer { try? archive.close() }
        try await handOver(archive, checksum, signature, version)
    }

    private static func askUpdater(archive: FileHandle, checksum: Data, signature: Data, version: String) async throws {
        let connection = NSXPCConnection(serviceName: (Bundle.main.bundleIdentifier ?? "") + ".updater")
        connection.remoteObjectInterface = NSXPCInterface(with: UpdateService.self)
        connection.resume()
        defer { connection.invalidate() }
        // One of the two is called, once: the error handler when the updater is missing, refuses this app or dies.
        try await withCheckedThrowingContinuation { (done: CheckedContinuation<Void, Error>) in
            let updater = connection.remoteObjectProxyWithErrorHandler { done.resume(throwing: $0) } as? UpdateService
            guard let updater else {
                return done.resume(throwing: Refused(errorDescription: "The updater is missing."))
            }
            updater.install(archive: archive, checksum: checksum, signature: signature, version: version) { failure in
                if let failure {
                    done.resume(throwing: Refused(errorDescription: failure))
                } else {
                    done.resume()
                }
            }
        }
    }
}
