import Foundation
import WidgetShared

/// Where downloads are saved: `~/Music/Echium`, which the sandbox lets the app into, or a folder picked in Settings.
/// macOS lets the app into that one because it was picked; the bookmark carries the permission to the next launch.
enum DownloadFolder {
    static let key = "downloadFolder"
    static let bookmarkKey = "downloadFolderBookmark"
    static let standard = URL(filePath: realHome, directoryHint: .isDirectory)
        .appending(path: "Music/Echium", directoryHint: .isDirectory)

    static var current: URL {
        UserDefaults.standard.string(forKey: key).map { URL(filePath: $0, directoryHint: .isDirectory) } ?? standard
    }

    /// `folder` comes from the open panel, which gave the app permission until it quits.
    static func choose(_ folder: URL, in defaults: UserDefaults = .standard) {
        defaults.set(folder.path(percentEncoded: false), forKey: key)
        defaults.set(try? folder.bookmarkData(options: .withSecurityScope), forKey: bookmarkKey)
    }

    /// At launch, for as long as the app runs.
    @discardableResult
    static func unlock(in defaults: UserDefaults = .standard) -> URL? {
        guard let bookmark = defaults.data(forKey: bookmarkKey) else { return nil }
        var isStale = false
        guard let folder = try? URL(resolvingBookmarkData: bookmark, options: .withSecurityScope,
                                    bookmarkDataIsStale: &isStale),
              folder.startAccessingSecurityScopedResource() else { return nil }
        if isStale { defaults.set(try? folder.bookmarkData(options: .withSecurityScope), forKey: bookmarkKey) }
        return folder
    }
}
