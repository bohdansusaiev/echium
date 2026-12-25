import Foundation

// FonolaUpdater.xpc, inside Fonola.app: launchd starts it when Fonola connects, outside Fonola's sandbox. Kept to what
// the sandbox forbids, which is replacing the app and reopening it.
let updater = Updater()
let listener = NSXPCListener.service()
listener.delegate = updater
listener.resume()
