import Foundation

/// The person's own home folder, `/Users/name`. In the sandbox `NSHomeDirectory()` is the app's container instead.
public let realHome: String = {
    #if DEBUG
    // The tests' apps stay in the home they're given.
    if let given = ProcessInfo.processInfo.environment["CFFIXED_USER_HOME"] { return given }
    #endif
    return getpwuid(getuid()).map { String(cString: $0.pointee.pw_dir) } ?? NSHomeDirectory()
}()

/// `path` as people write it: `~/Music` for a folder in their home.
public func abbreviatedPath(_ path: String) -> String {
    path == realHome || path.hasPrefix(realHome + "/") ? "~" + path.dropFirst(realHome.count) : path
}
