import AppKit
import SwiftUI
import Testing
@testable import TestSupport
@testable import Fonola

extension WindowTests {
    /// Throwaway: the window grows and shrinks as macOS zooms it; how long each step takes and what it looks like.
    @Test(.enabled(if: ProcessInfo.processInfo.environment["ZOOM"] != nil)) func zoomBench() async throws {
        let lib = FakeYouTube.Library(
            playlists: (1...200).map { .init(id: "VLPL\($0)", title: "Playlist \($0)", subtitle: "\($0) songs") },
            songs: [], liked: (1...300).map { .init(id: "l\($0)", title: "Song \($0)", artist: "A \($0)", album: "B", length: "3:10") },
            albums: (1...200).map { .init(id: "MPREb_\($0)", title: "Album \($0)", subtitle: "Artist \($0)") }, artists: [], moreHome: 6)
        let hold = ProcessInfo.processInfo.environment["HOLD"] == "1"
        try await TestWindow.with(lib, scrollBars: .overlay, animates: true) { fonola in
            let small = NSRect(x: 100, y: 60, width: 1100, height: 680), big = NSRect(x: 0, y: 0, width: 1728, height: 1050)
            for page in ["home", "albums", "liked"] {
                fonola.window.setFrame(small, display: true)
                try await fonola.open(page)
                for round in 0..<3 {
                    for (name, target) in [("grow", big), ("shrink", small)] {
                        let log = ZoomLog()
                        let start = Date.now
                        let token = NotificationCenter.default.addObserver(forName: NSWindow.didResizeNotification, object: fonola.window, queue: nil) { _ in
                            MainActor.assumeIsolated {
                                log.steps.append((Date.now.timeIntervalSince(start) * 1000, fonola.window.frame.width))
                                if round == 2, let view = fonola.window.contentView, let rep = view.bitmapImageRepForCachingDisplay(in: view.bounds) {
                                    view.cacheDisplay(in: view.bounds, to: rep); log.shots.append(rep)
                                }
                            }
                        }
                        let from = fonola.window.frame
                        log.steps.append((0, from.width))
                        if hold { WindowZoom.shared.hold(from: from.size, to: target.size); try await Task.sleep(for: .milliseconds(1)) }
                        for step in 1...18 {
                            let x = Double(step) / 18, e = x * x * (3 - 2 * x)
                            func mix(_ a: CGFloat, _ b: CGFloat) -> CGFloat { (a + (b - a) * e).rounded() }
                            fonola.window.setFrame(NSRect(x: mix(from.minX, target.minX), y: mix(from.minY, target.minY),
                                                        width: mix(from.width, target.width), height: mix(from.height, target.height)), display: true)
                            try await Task.sleep(for: .milliseconds(1))
                        }
                        if hold { WindowZoom.shared.release() }
                        let blocked = Date.now.timeIntervalSince(start) * 1000
                        let cpu = TestWindow.cpuSeconds()
                        try await fonola.settle()
                        NotificationCenter.default.removeObserver(token)
                        let steps = log.steps, shots = log.shots
                        let gaps = zip(steps.dropFirst(), steps).map { $0.t - $1.t }
                        if round < 2 {
                            print(String(format: "Z %@ %@ steps %d in %.0f ms, longest gap %.0f, median %.0f, after: %.0f ms cpu", page, name, steps.count,
                                         blocked, gaps.max() ?? 0, gaps.sorted().dropFirst(gaps.count / 2).first ?? 0, (TestWindow.cpuSeconds() - cpu) * 1000))
                        } else if let dir = ProcessInfo.processInfo.environment["SHOTS"], !shots.isEmpty {
                            for part in [0.3, 0.6, 0.95] {
                                let shot = shots[min(shots.count - 1, Int(Double(shots.count) * part))]
                                try shot.representation(using: .png, properties: [:])!.write(to: URL(filePath: "\(dir)/\(page)-\(name)-\(Int(part * 100)).png"))
                            }
                        }
                    }
                }
            }
        }
    }
}

@MainActor final class ZoomLog {
    var steps: [(t: Double, w: CGFloat)] = []
    var shots: [NSBitmapImageRep] = []
}
