import Foundation
import Synchronization
import UpdaterKit

/// Answers the app it sits in, and no other, once at a time.
final class Updater: NSObject, NSXPCListenerDelegate, UpdateService, Sendable {
    /// …/Echium.app/Contents/XPCServices/EchiumUpdater.xpc
    private let app = Bundle.main.bundleURL.resolvingSymlinksInPath()
        .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
    /// Read as the updater starts: after an update, what's on disk isn't the app that's running.
    private let caller: String?
    private let work = DispatchQueue(label: "updater")
    private let isDone = Mutex(false)

    override init() {
        // This very app, by the system's own measure of who it is: its signer, or its exact build.
        if app.pathExtension == "app", let id = Bundle(url: app)?.bundleIdentifier,
           Bundle.main.bundleIdentifier == id + ".updater", let own = CodeIdentity(of: app)?.requirementText {
            caller = "(\(own)) and identifier \"\(id)\""
        } else {
            caller = nil
        }
    }

    func listener(_ listener: NSXPCListener, shouldAcceptNewConnection connection: NSXPCConnection) -> Bool {
        guard let caller else { return false }
        connection.setCodeSigningRequirement(caller)   // checked by macOS on every message
        connection.exportedInterface = NSXPCInterface(with: UpdateService.self)
        connection.exportedObject = self
        connection.resume()
        return true
    }

    func install(
        archive: FileHandle, checksum: Data, signature: Data, version: String,
        reply: @escaping @Sendable (String?) -> Void
    ) {
        guard let caller = NSXPCConnection.current()?.processIdentifier else { return }
        work.async { [self] in
            guard !isDone.withLock({ $0 }) else {
                return reply("Echium was updated already. Quit it and open it again.")
            }
            let key = Bundle.main.object(forInfoDictionaryKey: "EchiumReleaseKey") as? String
            do {
                try AppReplacer(installed: app, releaseKey: key)
                    .replace(with: archive, checksum: checksum, signature: signature, version: version)
                isDone.withLock { $0 = true }
                reopen(after: caller)
                reply(nil)
            } catch {
                reply(error.localizedDescription)
            }
        }
    }

    /// Opens the app once the running one has quit, or not at all if it hasn't within a minute. A shell does it, as
    /// macOS ends the updater along with the app. Its values are arguments, so they need no quoting.
    private func reopen(after pid: pid_t) {
        let shell = Process()
        shell.executableURL = URL(filePath: "/bin/sh")
        let script = """
            n=0
            while kill -0 "$1" 2>/dev/null; do n=$((n + 1)); [ $n -gt 300 ] && exit; sleep 0.2; done
            exec /usr/bin/open "$2"
            """
        shell.arguments = ["-c", script, "updater", String(pid), app.path]
        try? shell.run()
    }
}
