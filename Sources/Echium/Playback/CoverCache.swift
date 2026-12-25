import Foundation

/// The covers kept on disk, in a folder of their own. Older versions kept every answer in the one macOS gives an app,
/// with the headers it was asked for with, the Google session's among them: that one is deleted.
enum CoverCache {
    /// On disk alone, some 4,000 covers: `Covers` has the ones in use decoded, and what a memory cache of 8 MB kept took
    /// 16 MB, to save nothing over reading them from disk.
    static func make(in caches: URL = folder) -> URLCache {
        removeOld(in: caches)
        return URLCache(memoryCapacity: 0, diskCapacity: 256 << 20, directory: caches.appending(path: "Covers"))
    }

    private static var folder: URL {
        URL.cachesDirectory.appending(path: Bundle.main.bundleIdentifier ?? ProcessInfo.processInfo.processName)
    }

    private static func removeOld(in caches: URL) {
        for name in ["Cache.db", "Cache.db-wal", "Cache.db-shm", "fsCachedData"] {
            try? FileManager.default.removeItem(at: caches.appending(path: name))
        }
    }
}
