import Foundation
import Testing

/// Lets several processes share one suite's tests: each case is run by whichever process gets to it first, so they all
/// finish together and no list says who runs what. Without `ECHIUM_SHARE`, a folder they all know, every case runs.
///
/// A case is known by its test and its place among the test's cases, so the suite has to be `.serialized`.
struct Shared: SuiteTrait, TestTrait, TestScoping {
    var isRecursive: Bool { true }

    func provideScope(for test: Test, testCase: Test.Case?,
                      performing body: @Sendable () async throws -> Void) async throws {
        guard testCase != nil, !test.isSuite, let folder = ProcessInfo.processInfo.environment["ECHIUM_SHARE"] else {
            return try await body()
        }
        let name = "\(test.name) \(await Cases.shared.next(of: test.id))".replacingOccurrences(of: "/", with: ":")
        // Made by one process only: the others find it there. Any other failure is a failure, not a case left out.
        let file = open("\(folder)/\(name)", O_CREAT | O_EXCL | O_WRONLY, 0o600)
        if file < 0, errno == EEXIST { return }
        try #require(file >= 0, "can't share \(name): \(String(cString: strerror(errno)))")
        defer {
            _ = write(file, "done", 4)   // for scripts/test.sh: none was given up halfway
            close(file)
        }
        try await body()
    }

    private actor Cases {
        static let shared = Cases()
        private var seen: [Test.ID: Int] = [:]

        func next(of test: Test.ID) -> Int {
            seen[test, default: 0] += 1
            return seen[test]!
        }
    }
}

extension Trait where Self == Shared {
    static var shared: Self { Self() }
}
