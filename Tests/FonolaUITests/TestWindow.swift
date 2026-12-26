import AppKit
import ObjectiveC
import SwiftUI
import YTMKit
import Testing
@testable import TestSupport
@testable import Fonola

/// Every test with a window, one after another: they share the process's settings and `FakeYouTube`.
@MainActor @Suite(.serialized, .shared) struct WindowTests {
    /// And one run after another on one Mac, whichever folder it's from: they'd share the settings and the account's files.
    /// Runs with homes of their own share neither, and go side by side: `CFFIXED_USER_HOME`, and for the settings, which
    /// macOS otherwise keeps in one process for all, `__CFPREFERENCES_AVOID_DAEMON=1`.
    private static let turn = flock(open(folder + "/fonola-ui-tests.lock", O_CREAT | O_RDWR, 0o600), LOCK_EX)
    private static let folder = ProcessInfo.processInfo.environment["CFFIXED_USER_HOME"] ?? NSTemporaryDirectory()

    init() { _ = Self.turn }
}

/// Fonola's real main window, signed in to `FakeYouTube`'s account: the app's own views, player and requests. It's
/// never on screen, so it takes nothing from whoever runs the tests.
@MainActor final class TestWindow {
    let window: NSWindow
    let account: Account
    let player: Player
    /// Nothing downloaded: a test that needs some puts it in.
    let downloads: Downloads
    private let downloadsFile = FileManager.default.temporaryDirectory.appending(path: "\(UUID().uuidString).json")
    private let savedSettings: [String: Any]
    private let animates: Bool
    private static let settings = ProcessInfo.processInfo.processName

    /// Runs `body` with a window on `library`, then puts the settings back and deletes what the app kept on disk.
    /// Without `animates`, every change is there at once: half a second less for each page opened.
    static func with(_ library: FakeYouTube.Library, size: NSSize = NSSize(width: 1280, height: 800),
                     scrollBars: NSScroller.Style = .legacy, signedIn: Bool = true,
                     animates: Bool = false, player: PlayerStyle = .standard,
                     _ body: (TestWindow) async throws -> Void) async throws {
        ScrollBars.use(scrollBars)
        let window = try await TestWindow(library, size: size, signedIn: signedIn, animates: animates, style: player)
        do { try await body(window) } catch {
            window.close()
            throw error
        }
        window.close()
    }

    /// A newer version there is, for a look at it.
    static var updates: UpdateChecker?

    private init(_ library: FakeYouTube.Library, size: NSSize, signedIn: Bool, animates: Bool,
                 style: PlayerStyle) async throws {
        URLProtocol.registerClass(FakeYouTube.self)
        YouTubeConnection.pretend = [FakeYouTube.self]
        FakeYouTube.library = library
        self.animates = animates
        let defaults = UserDefaults.standard
        savedSettings = defaults.persistentDomain(forName: Self.settings) ?? [:]
        defaults.removePersistentDomain(forName: Self.settings)
        defaults.set(style.rawValue, forKey: "playerStyle")
        let saved = SavedAccount(id: "fonola-ui-tests", name: "Test Listener")
        defaults.setVolatileDomain(signedIn ? ["accounts": try JSONEncoder().encode([saved])] : [:],
                                   forName: UserDefaults.argumentDomain)
        account = Account()
        // A song is asked for, and goes on loading: nothing is ever heard.
        player = Player(resolve: { _ in
            try await Task.sleep(for: .seconds(3600))
            throw CancellationError()
        })
        window = NSWindow(contentRect: NSRect(origin: .zero, size: size), styleMask: [.titled, .resizable],
                          backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        downloads = Downloads(indexURL: downloadsFile)
        let host = NSHostingView(rootView: AnyView(RootView().environment(player).environment(account)
            .environment(downloads)
            .environment(Self.updates)
            .environment(\.tourMoves, animates)   // it never settles else
            .tint(AccentChoice.standard.tint)
            .transaction {
                if !animates { ($0.animation, $0.disablesAnimations) = (nil, true) }
            }))
        host.sizingOptions = []   // the window's size is ours
        window.contentView = host
        window.setContentSize(size)
        if signedIn {   // given its cookies here, the account never goes to the Keychain
            await account.use(Identity(account: saved.id), cookies: "SAPISID=test; __Secure-3PAPISID=test")
        } else {
            await ytm.setAuth(nil)
        }
        try await settle()
    }

    private func close() {
        window.close()
        account.library.forget(account: "fonola-ui-tests")
        UserDefaults.standard.setPersistentDomain(savedSettings, forName: Self.settings)
    }

    /// Goes to a page by the dev harness's name for it ("albums", or a playlist's `VL…`), and waits for it.
    func open(_ page: String) async throws {
        try await ask(["page": page])
    }

    /// The window's own title bar and toolbar over the content, as in the app: they're over it for clicks too.
    func looksLikeTheApp() {
        window.styleMask = [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView]
        window.titlebarAppearsTransparent = true
        window.toolbarStyle = .unified
        (window.contentView as? NSHostingView<AnyView>)?.sceneBridgingOptions = .all
    }

    /// ⌘F.
    func pressFind() async throws {
        let key = NSEvent.keyEvent(with: .keyDown, location: .zero, modifierFlags: .command, timestamp: 0,
                                   windowNumber: window.windowNumber, context: nil, characters: "f",
                                   charactersIgnoringModifiers: "f", isARepeat: false, keyCode: 3)
        #expect(window.performKeyEquivalent(with: try #require(key)), "⌘F does something")
        try await settle()
    }

    /// Types in the search field, as by hand: the list under it opens.
    func type(_ words: String) async throws {
        try await pressFind()
        let field = try #require(searchField)
        field.stringValue = words
        field.delegate?.controlTextDidChange?(Notification(name: NSControl.textDidChangeNotification, object: field))
        // YouTube Music is asked a moment after the last letter.
        let asks = "music/get_search_suggestions " + words, limit = Date.now.addingTimeInterval(5)
        while !words.isEmpty, FakeYouTube.asked.last != asks, Date.now < limit { try await Task.sleep(for: .milliseconds(10)) }
        try await settle()
    }

    /// A key pressed in the search field.
    func press(key: Selector) async throws {
        (searchField?.currentEditor() as? NSTextView)?.doCommand(by: key)
        try await settle()
    }

    /// The page's search field.
    var searchField: NSTextField? {
        func field(in view: NSView) -> NSTextField? {
            if let field = view as? NSTextField, field.isEditable { return field }
            return view.subviews.lazy.compactMap(field).first
        }
        return window.contentView.flatMap(field)
    }

    /// A click, at a place in the window, on SwiftUI's own controls: an AppKit one follows the pointer in a loop of its own.
    func click(_ place: NSPoint) {
        for type in [NSEvent.EventType.leftMouseDown, .leftMouseUp] {
            window.sendEvent(NSEvent.mouseEvent(
                with: type, location: place, modifierFlags: [], timestamp: ProcessInfo.processInfo.systemUptime,
                windowNumber: window.windowNumber, context: nil, eventNumber: 0, clickCount: 1, pressure: 1)!)
        }
    }

    /// A click that the search hears of too. In the app it does so from the app's own events, which end a test's
    /// process; so does a press on the title bar, which waits for the next event: `sends` is false there.
    func clickHeardBySearch(_ place: NSPoint, sends: Bool = true) async throws {
        func watchers(in view: NSView) -> [PressOutside.WatchView] {
            [view as? PressOutside.WatchView].compactMap(\.self) + view.subviews.flatMap(watchers)
        }
        let press = NSEvent.mouseEvent(
            with: .leftMouseDown, location: place, modifierFlags: [], timestamp: ProcessInfo.processInfo.systemUptime,
            windowNumber: window.windowNumber, context: nil, eventNumber: 0, clickCount: 1, pressure: 1)!
        window.contentView.map(watchers)?.forEach { $0.look(at: press) }
        if sends { click(place) }
        try await settle()
    }

    /// ⌘[ or ⌘], as the Go menu has them: the window has a button only on a page opened from another.
    func goBack() async throws { try await ask(["go": "back"]) }
    func goForward() async throws { try await ask(["go": "forward"]) }

    /// What the dev harness's `ui` tool does: `upNext`, `nowPlaying`, `query`.
    func ask(_ what: [String: Any]) async throws {
        NotificationCenter.default.post(name: .devUI, object: nil, userInfo: what)
        try await settle()
    }

    /// Songs downloaded earlier, read as at launch. Once a window.
    func hasDownloaded(_ titles: [String]) async throws {
        var index = DownloadIndex()
        for title in titles {
            let file = FileManager.default.temporaryDirectory.appending(path: "\(UUID().uuidString).m4a")
            try Data("song".utf8).write(to: file)
            index.songs[title] = DownloadedSong(videoID: title, title: title, artist: "Artist", file: file, size: 4)
            index.items.append(DownloadItem(id: title, kind: .song, title: title, subtitle: "Artist", videoIDs: [title]))
        }
        try JSONEncoder().encode(index).write(to: downloadsFile)
        await downloads.load()
        try await settle()
    }

    func resize(_ size: NSSize) async throws {
        window.setContentSize(size)
        try await settle()
    }

    /// Lays the window out until the app has nothing left to do or to ask for. What freezes Fonola on screen (a page that gains and
    /// loses its scroll bar without end, a list that keeps guessing its height) never gets there, and throws.
    /// A song that's playing is paused first: the bars beside it never stop moving.
    ///
    /// Done is no work on the main thread, no new request and every other thread asleep, for longer than a frame lasts.
    /// Where some other thread never sleeps, the main thread alone tells, over a longer time.
    func settle() async throws {
        if player.isPlaying { player.togglePlay() }
        let limit = Date.now.addingTimeInterval(10), frame = animates ? 8 : 5
        var quiet = 0, asleep = 0
        while quiet < 16, asleep < frame, Date.now < limit {
            let before = Self.cpuSeconds(), asked = FakeYouTube.asked.count
            window.layoutIfNeeded()
            try? await Task.sleep(for: .milliseconds(5))
            quiet = Self.cpuSeconds() - before < 0.001 && FakeYouTube.asked.count == asked ? quiet + 1 : 0
            asleep = quiet > 0 && Self.othersAreAsleep ? asleep + 1 : 0
        }
        if quiet < 16, asleep < frame {
            throw NeverSettles(window: window.frame.size, page: page?.documentView?.frame.size ?? .zero)
        }
    }

    /// Whether every thread but this one waits for something: nothing is being read, decoded or answered.
    private static var othersAreAsleep: Bool {
        var list: thread_act_array_t?, count: mach_msg_type_number_t = 0
        guard task_threads(mach_task_self_, &list, &count) == KERN_SUCCESS, let list else { return false }
        let threads = UnsafeBufferPointer(start: list, count: Int(count)), this = pthread_mach_thread_np(pthread_self())
        defer {
            threads.forEach { mach_port_deallocate(mach_task_self_, $0) }
            vm_deallocate(mach_task_self_, vm_address_t(UInt(bitPattern: list)),
                          vm_size_t(threads.count * MemoryLayout<thread_t>.stride))
        }
        return threads.allSatisfy { thread in
            var info = thread_basic_info()
            var size = mach_msg_type_number_t(MemoryLayout<thread_basic_info>.size / MemoryLayout<natural_t>.size)
            let answer = withUnsafeMutablePointer(to: &info) {
                $0.withMemoryRebound(to: integer_t.self, capacity: Int(size)) {
                    thread_info(thread, thread_flavor_t(THREAD_BASIC_INFO), $0, &size)
                }
            }
            return thread == this || answer != KERN_SUCCESS || info.run_state == TH_STATE_WAITING
        }
    }

    struct NeverSettles: Error { let window: NSSize, page: NSSize }

    /// How long the main thread has worked so far. Waiting, and whatever else the Mac is doing, don't count.
    static func cpuSeconds() -> Double { Double(clock_gettime_nsec_np(CLOCK_THREAD_CPUTIME_ID)) / 1e9 }

    // MARK: Scrolling

    /// Everything that scrolls up and down, the widest first: the page, then Up Next and the sidebar.
    var scrollViews: [NSScrollView] {
        func all(_ view: NSView) -> [NSScrollView] {
            view.subviews.flatMap { [$0 as? NSScrollView].compactMap(\.self) + all($0) }
        }
        return (window.contentView.map(all) ?? []).filter { $0.frame.height > 200 }
            .sorted { $0.frame.width > $1.frame.width }
    }
    var page: NSScrollView? { scrollViews.first }
    var sidebar: NSScrollView? { scrollViews.last }

    /// Scrolls to `part` of the way down, 0 to 1.
    func scroll(_ view: NSScrollView, to part: Double) async throws {
        let hidden = (view.documentView?.frame.height ?? 0) - view.contentView.bounds.height
        let top = -view.contentInsets.top
        view.contentView.scroll(to: NSPoint(x: view.contentView.bounds.minX, y: max(top, hidden * part)))
        view.reflectScrolledClipView(view.contentView)
        try await settle()
    }
}

/// What macOS says about scroll bars: always there and taking room (`legacy`), or over the page (`overlay`). The real
/// setting is read once a process, so its answer is replaced.
@MainActor enum ScrollBars {
    private static var style = NSScroller.Style.legacy
    private static var isReplaced = false

    static func use(_ style: NSScroller.Style) {
        self.style = style
        if !isReplaced, let method = class_getClassMethod(NSScroller.self,
                                                          #selector(getter: NSScroller.preferredScrollerStyle)) {
            isReplaced = true
            let answer: @convention(block) (AnyObject) -> Int = { _ in MainActor.assumeIsolated { Self.style.rawValue } }
            method_setImplementation(method, imp_implementationWithBlock(answer))
        }
        NotificationCenter.default.post(name: NSScroller.preferredScrollerStyleDidChangeNotification, object: nil)
    }
}

/// Ends the run, saying what it was doing, if `body` isn't done in `seconds`: a test whose own thread is stuck in
/// SwiftUI's layout can't fail, only hang.
@MainActor func unlessStuck<T>(_ what: String, seconds: Double = 20, _ body: () async throws -> T) async rethrows -> T {
    let stuck = DispatchWorkItem {
        FileHandle.standardError.write(Data("✘ Fonola froze for \(Int(seconds)) s: \(what)\n".utf8))
        exit(1)
    }
    DispatchQueue.global().asyncAfter(deadline: .now() + seconds, execute: stuck)
    defer { stuck.cancel() }
    return try await body()
}
