import AppKit
import Testing
@testable import TestSupport
@testable import Fonola

/// The longest the main thread is kept in one go as a page opens: a number to compare two builds by, not a test that
/// fails. Processor time and instructions of the main thread alone, so other work on the Mac hardly counts.
///
///     FONOLA_STALL=10 swift test --filter openingStalls      # 10 times each page
extension WindowTests {
    nonisolated static let stallRounds = ProcessInfo.processInfo.environment["FONOLA_STALL"].flatMap(Int.init) ?? 0

    @Test(.enabled(if: stallRounds > 0, "set FONOLA_STALL to how many times to open each page"),
          arguments: ["home", "explore"])
    func openingStalls(page: String) async throws {
        var library = Self.library(of: 60)
        library.moreHome = 12
        try await TestWindow.with(library, scrollBars: .overlay) { fonola in
            try await fonola.open(page)
            var longest: [Turn] = [], all: [Turn] = [], arrived: [Double] = []
            for _ in 0..<Self.stallRounds {
                try await fonola.open("downloads")
                let turns = Turns(), start = Date.now
                NotificationCenter.default.post(name: .devUI, object: nil, userInfo: ["page": page])
                var last = 0.0, height: CGFloat = 0
                for _ in 0..<40 {
                    fonola.window.layoutIfNeeded()
                    CATransaction.flush()
                    let now = fonola.page?.documentView?.frame.height ?? 0
                    if now != height { (height, last) = (now, Date.now.timeIntervalSince(start) * 1000) }
                    try await Task.sleep(for: .milliseconds(4))   // the run loop turns
                }
                turns.stop()
                longest.append(turns.all.max { $0.ms < $1.ms } ?? Turn())
                all.append(turns.all.reduce(Turn()) {
                    Turn(ms: $0.ms + $1.ms, instructions: $0.instructions + $1.instructions)
                })
                arrived.append(last)
                if longest.count == Self.stallRounds {
                    print("turns over 2 ms:", turns.all.filter { $0.ms > 2 }.map { String(format: "%.1f", $0.ms) })
                }
            }
            func middle(_ values: [Double]) -> String { String(format: "%.1f", values.sorted()[values.count / 2]) }
            func both(_ turns: [Turn]) -> String {
                "\(middle(turns.map(\.ms))) ms, \(middle(turns.map(\.instructions))) M instructions"
            }
            print("stall \(page): longest \(both(longest)); in all \(both(all)); height final at \(middle(arrived)) ms")
        }
    }
}

private struct Turn { var ms = 0.0, instructions = 0.0 }

/// Each turn of the main run loop, from waking to sleeping again.
@MainActor private final class Turns {
    private(set) var all: [Turn] = []
    private var began = Turns.now
    private var observer: CFRunLoopObserver?

    init() {
        let activities: CFRunLoopActivity = [.afterWaiting, .beforeWaiting]
        observer = CFRunLoopObserverCreateWithHandler(nil, activities.rawValue, true, 10_000_000) {
            [weak self] _, activity in
            MainActor.assumeIsolated {
                guard let self else { return }
                let now = Self.now
                if activity == .beforeWaiting {
                    self.all.append(Turn(ms: now.ms - self.began.ms,
                                         instructions: now.instructions - self.began.instructions))
                }
                self.began = now
            }
        }
        CFRunLoopAddObserver(CFRunLoopGetMain(), observer, .commonModes)
    }

    func stop() { CFRunLoopRemoveObserver(CFRunLoopGetMain(), observer, .commonModes) }

    private typealias Counts = @convention(c) (Int32, UnsafeMutableRawPointer, Int) -> Int32
    private static let counts = dlsym(UnsafeMutableRawPointer(bitPattern: -2), "thread_selfcounts")
        .map { unsafeBitCast($0, to: Counts.self) }

    private static var now: Turn {
        var values: (UInt64, UInt64) = (0, 0)   // instructions, cycles
        if let counts { _ = withUnsafeMutableBytes(of: &values) { counts(1, $0.baseAddress!, 16) } }
        return Turn(ms: TestWindow.cpuSeconds() * 1000, instructions: Double(values.0) / 1e6)
    }
}
