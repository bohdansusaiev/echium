import Foundation
import Testing

/// Settings kept in memory alone. A suite of its own left a file in Library/Preferences for every test, each time they
/// ran, and `removePersistentDomain` only empties it: a Mac had 897 of them.
final class MemoryDefaults: UserDefaults, @unchecked Sendable {
    private let lock = NSLock()
    private var values: [String: Any] = [:]

    init() { super.init(suiteName: nil)! }

    override func object(forKey key: String) -> Any? { lock.withLock { values[key] } }
    override func removeObject(forKey key: String) { lock.withLock { values[key] = nil } }
    override func set(_ value: Any?, forKey key: String) { lock.withLock { values[key] = value } }
    override func set(_ value: Bool, forKey key: String) { set(value as Any?, forKey: key) }
    override func set(_ value: Int, forKey key: String) { set(value as Any?, forKey: key) }
    override func set(_ value: Double, forKey key: String) { set(value as Any?, forKey: key) }

    override func string(forKey key: String) -> String? { object(forKey: key) as? String }
    override func data(forKey key: String) -> Data? { object(forKey: key) as? Data }
    override func array(forKey key: String) -> [Any]? { object(forKey: key) as? [Any] }
    override func stringArray(forKey key: String) -> [String]? { object(forKey: key) as? [String] }
    override func dictionary(forKey key: String) -> [String: Any]? { object(forKey: key) as? [String: Any] }
    override func bool(forKey key: String) -> Bool { object(forKey: key) as? Bool ?? false }
    override func integer(forKey key: String) -> Int { object(forKey: key) as? Int ?? 0 }
    override func double(forKey key: String) -> Double { object(forKey: key) as? Double ?? 0 }
}

struct MemoryDefaultsTests {
    @Test func keepsToItself() {
        let key = "echium-memory-\(UUID())", settings = MemoryDefaults()
        settings.set("a", forKey: key)
        settings.set(true, forKey: key + "b")
        settings.set(3, forKey: key + "i")
        #expect(settings.string(forKey: key) == "a" && settings.bool(forKey: key + "b") && settings.integer(forKey: key + "i") == 3)
        #expect(UserDefaults.standard.object(forKey: key) == nil && MemoryDefaults().object(forKey: key) == nil)
        settings.removeObject(forKey: key)
        #expect(settings.object(forKey: key) == nil)
    }
}
