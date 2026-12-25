import Foundation
import os
import Testing
@testable import YTMKit

/// A made-up player script prepared by EJS as YouTube's is.
@Suite(.serialized) struct PlayerPreparationTests {
    @Test func aPlayerIsPreparedAndSolves() async throws {
        let prepared = Prepared(FakePlayer.script(functions: 50))
        defer { prepared.remove() }
        #expect(try await prepared.solver.solve(n: ["abc"], sig: ["x=y"]) == ["abc": "cba", "x=y": "x=y!"])
        #expect(prepared.kept == ["0e2e0e2e.js"])
    }

    /// Every song signed in asks for the timestamp: 30 MB of solvers aren't loaded for it.
    @Test func theTimestampAloneLoadsNoSolvers() async throws {
        let prepared = Prepared(FakePlayer.script(functions: 50))
        defer { prepared.remove() }
        #expect(try await prepared.solver.signatureTimestamp() == 20788)
        let next = prepared.another()
        #expect(try await next.signatureTimestamp() == 20788)
        #expect(await !next.isLoaded)
        #expect(try await next.solve(n: ["abc"], sig: []) == ["abc": "cba"])
    }

    /// Asked for both at once, whoever comes first, each gets what it asked for.
    @Test func theTimestampAndAnAnswerAtOnce() async throws {
        let prepared = Prepared(FakePlayer.script(functions: 50))
        defer { prepared.remove() }
        _ = try await prepared.solver.signatureTimestamp()
        for _ in 0..<20 {
            let next = prepared.another()
            async let first = next.signatureTimestamp()
            async let answer = next.solve(n: ["abc"], sig: [])
            async let second = next.signatureTimestamp()
            #expect(try await (first, answer, second) == (20788, ["abc": "cba"], 20788))
        }
    }

    @Test func aPlayerThatFailsToRunIsNotKept() async throws {
        let prepared = Prepared(FakePlayer.script(functions: 5, more: "var broken = nothingByThisName.at;"))
        defer { prepared.remove() }
        await #expect(throws: YTMError.self) { try await prepared.solver.signatureTimestamp() }
        #expect(prepared.kept.isEmpty)
    }

    /// `BENCH=1`: how much memory a player as large as YouTube's takes, and how much of it stays.
    /// `PLAYER=<file>` prepares that one instead.
    @Test(.enabled(if: ProcessInfo.processInfo.environment["BENCH"] != nil)) func memoryBench() async throws {
        let file = ProcessInfo.processInfo.environment["PLAYER"]
        let script = try file.map { try String(contentsOfFile: $0, encoding: .utf8) }
            ?? FakePlayer.script(functions: 9000)
        let prepared = Prepared(script)
        defer { prepared.remove() }
        try await Footprint.measure("prepare, \(script.utf8.count) bytes") {
            _ = try await prepared.solver.signatureTimestamp()
        }
        let next = prepared.another()
        try await Footprint.measure("timestamp from the cache") { _ = try await next.signatureTimestamp() }
        try await Footprint.measure("solve from the cache") { _ = try await next.solve(n: ["abc"], sig: []) }
    }
}

/// A solver of its own, with a cache folder of its own, whose YouTube has `script` for its player.
private struct Prepared {
    let folder = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
    let solver: ChallengeSolver

    init(_ script: String) {
        FakePlayer.current.withLock { $0 = Data(script.utf8) }
        solver = Self.solver(folder)
    }

    /// As after a relaunch.
    func another() -> ChallengeSolver { Self.solver(folder) }

    var kept: [String] { (try? FileManager.default.contentsOfDirectory(atPath: folder.path)) ?? [] }
    func remove() { try? FileManager.default.removeItem(at: folder) }

    private static func solver(_ folder: URL) -> ChallengeSolver {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [FakePlayer.self]
        return ChallengeSolver(session: URLSession(configuration: configuration), cacheDirectory: folder)
    }
}

/// Answers for the player version and its script, which turns `n` around and puts a `!` after `sig`.
private final class FakePlayer: URLProtocol, @unchecked Sendable {
    static let current = OSAllocatedUnfairLock(initialState: Data())

    static func script(functions: Int, more: String = "") -> String {
        let padding = (0..<functions).map { i in
            """
            var f\(i)=function(a,b){this.a=a;if(b>\(i)&&a!=null){\
            for(var c=0,d=[];c<b;c++)d.push({k:c,v:a[c]||"w\(i)…"});\
            return d.map(function(e){return e.k*\(i % 97)+(e.v?e.v.length:0)}).filter(Boolean)}\
            switch(a){case 1:return b;case 2:return[b,a];default:return a?b:{a:a,b:b}}};
            """
        }.joined(separator: "\n")
        return """
            var _yt_player={};(function(g){var info={signatureTimestamp:20788};
            \(padding)
            function Link(s){this.m={s:s}}
            Link.prototype.set=function(k,v){this.m[k]=v};
            Link.prototype.get=function(k){return this.m[k]};
            Link.prototype.turn=function(){this.m.n&&(this.m.n=this.m.n.split("").reverse().join(""));\
            this.m.s&&(this.m.s+="!")};
            function make(a,b,c){var u=new Link(c);u.set("alr","yes");return u}
            \(more)
            })(_yt_player);
            """
    }

    override static func canInit(with request: URLRequest) -> Bool { true }
    override static func canonicalRequest(for request: URLRequest) -> URLRequest { request }
    override func stopLoading() {}
    override func startLoading() {
        let isVersion = request.url?.path == "/iframe_api"
        let data = isVersion ? Data("'/s/player/0e2e0e2e/'".utf8) : Self.current.withLock(\.self)
        let response = HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!
        client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
        client?.urlProtocol(self, didLoad: data)
        client?.urlProtocolDidFinishLoading(self)
    }
}

/// What Activity Monitor calls memory.
private enum Footprint {
    static var now: Double {
        var info = task_vm_info_data_t()
        var count = mach_msg_type_number_t(MemoryLayout<task_vm_info_data_t>.size / MemoryLayout<integer_t>.size)
        _ = withUnsafeMutablePointer(to: &info) {
            $0.withMemoryRebound(to: integer_t.self, capacity: Int(count)) {
                task_info(mach_task_self_, task_flavor_t(TASK_VM_INFO), $0, &count)
            }
        }
        return Double(info.phys_footprint) / 1_048_576
    }

    static func measure(_ name: String, _ work: () async throws -> Void) async throws {
        let before = now
        let peak = OSAllocatedUnfairLock(initialState: before), isDone = OSAllocatedUnfairLock(initialState: false)
        Thread.detachNewThread {
            while !isDone.withLock(\.self) {
                peak.withLock { $0 = max($0, now) }
                usleep(500)
            }
        }
        let start = ContinuousClock.now
        try await work()
        let took = start.duration(to: .now)
        isDone.withLock { $0 = true }
        try await Task.sleep(for: .seconds(2))
        print("MB \(name): before \(Int(before)), peak \(Int(peak.withLock(\.self))), 2 s later \(Int(now)); \(took)")
    }
}
