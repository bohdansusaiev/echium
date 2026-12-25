import AVFoundation
import Foundation
import Testing
@testable import TestSupport
@testable import YTMKit
@testable import Fonola

/// googlevideo and YouTube with a real network's delays.
final class SlowYouTube: URLProtocol, @unchecked Sendable {
    override static func canInit(with request: URLRequest) -> Bool { request.url?.host != "127.0.0.1" }
    override static func canonicalRequest(for request: URLRequest) -> URLRequest { request }
    override func stopLoading() {}
    static let zero = Date.now
    override func startLoading() {
        let url = request.url!
        var (status, type, data) = FakeYouTube.answer(url, body: Data(#"{"videoId":"x"}"#.utf8))
        var delay = 0.13
        if url.path == "/videoplayback" {
            let r = (request.value(forHTTPHeaderField: "Range") ?? "").dropFirst(6).split(separator: "-").compactMap { Int($0) }
            if r.count == 2 { data = data.count > r[0] ? data[r[0]...min(r[1], data.count - 1)] : Data(); status = 206 }
            // The fixture is silence: as many bytes as real music would be (16 KB a second), at 3 MB/s.
            delay = 0.05 + Double(data.count) / 610 * 16_000 / 3_000_000
            if ProcessInfo.processInfo.environment["LOG"] != nil { print(String(format: "  %.3f range %@ %.0f ms", Date.now.timeIntervalSince(StartBench.asked), request.value(forHTTPHeaderField: "Range") ?? "", delay * 1000)) }
        }
        // Settled before they go to another thread: Swift 6.2, which CI has, takes no `var` there.
        let (code, kind, bytes) = (status, type, data)
        DispatchQueue.global().asyncAfter(deadline: .now() + delay) { [self] in
            client?.urlProtocol(self, didReceive: HTTPURLResponse(url: url, statusCode: code, httpVersion: "HTTP/1.1", headerFields: ["Content-Type": kind])!, cacheStoragePolicy: .notAllowed)
            client?.urlProtocol(self, didLoad: bytes)
            client?.urlProtocolDidFinishLoading(self)
        }
    }
}

@MainActor enum StartBench { nonisolated(unsafe) static var asked = Date.now }

extension WindowTests {
    @Test(.enabled(if: ProcessInfo.processInfo.environment["BENCH"] != nil)) func startBench() async throws {
        URLProtocol.registerClass(SlowYouTube.self)
        YouTubeConnection.pretend = [SlowYouTube.self]
        defer { URLProtocol.unregisterClass(SlowYouTube.self) }
        FakeYouTube.library = .init()
        let player = Player(resolve: { id in
            let stream = try await ytm.stream(videoID: id, opus: true)
            _ = await OpusServer.shared.start()
            print(String(format: "  resolved %.0f ms", Date.now.timeIntervalSince(StartBench.asked) * 1000))
            return stream
        }, musicEdge: (ProcessInfo.processInfo.environment["KNOB"] ?? "").contains("E") ? nil : MusicEdges.find)
        let knob = ProcessInfo.processInfo.environment["KNOB"] ?? ""
        var times: [Double] = []
        for n in 0..<8 {
            let items = (0..<3).map { QueueItem(videoID: "song\(n)\($0)xxxxx", title: "t", artist: "") }
            if knob.contains("D") { player.expect(items[0].videoID); try await Task.sleep(for: .milliseconds(200)) }
            StartBench.asked = .now
            player.play(items)
            while Date.now.timeIntervalSince(StartBench.asked) < 3, !player.decks.contains(where: { $0.rate > 0 && $0.currentTime().seconds > 0 }) { try await Task.sleep(for: .milliseconds(2)) }
            times.append(Date.now.timeIntervalSince(StartBench.asked) * 1000)
            print(String(format: "sound %.0f ms", times.last!))
            try await Task.sleep(for: .milliseconds(500))
        }
        player.togglePlay()
        let s = times.dropFirst(2).sorted()
        print(String(format: "FIRST %.0f", times[0]))
        print(String(format: "START median %.0f min %.0f max %.0f", s[s.count / 2], s.first!, s.last!))
    }
}
