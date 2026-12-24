import Foundation

// EchiumUpdater.xpc, inside Echium.app: launchd starts it when Echium connects, outside Echium's sandbox. Kept to what
// the sandbox forbids, which is replacing the app and reopening it.
let updater = Updater()
let listener = NSXPCListener.service()
listener.delegate = updater
listener.resume()
