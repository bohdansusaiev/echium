import Foundation
import Testing
@testable import Echium

/// The Dock icon while a song plays: the still one unless the moving bars are picked.
struct DockIconTests {
    @Test func barsMoveOnlyWhenPicked() throws {
        let defaults = try #require(UserDefaults(suiteName: "echium-tests-\(UUID())"))
        #expect(PlayingIcon.chosen(in: defaults) == .stillBars)
        for icon in PlayingIcon.allCases {
            defaults.set(icon.rawValue, forKey: PlayingIcon.key)
            #expect(PlayingIcon.chosen(in: defaults) == icon)
        }
        defaults.set("playBadge", forKey: PlayingIcon.key)   // an option until 0.1.1
        #expect(PlayingIcon.chosen(in: defaults) == .stillBars)
    }

    @Test func barsNeverShrinkToABallOrOutgrowTheIcon() {
        for step in 0..<100 {
            let levels = DockBars.levels(at: Double(step) / 100)
            #expect(levels.count == DockBars.still.count)
            #expect(levels.allSatisfy { (0.599...1.001).contains($0) })
        }
    }

    @Test func followsTheDocksLightAndDarkIcons() throws {
        let defaults = try #require(UserDefaults(suiteName: "echium-tests-\(UUID())"))
        for (style, interface, isDark) in [
            ("RegularLight", "Dark", false), ("RegularDark", "Light", true), ("TintedDark", "Light", true),
            ("RegularAutomatic", "Dark", true), ("RegularAutomatic", "Light", false), ("", "Dark", false)
        ] {
            defaults.set(style, forKey: "AppleIconAppearanceTheme")
            defaults.set(interface, forKey: "AppleInterfaceStyle")
            #expect(PlayingIcon.isDark(in: defaults) == isDark, "\(style), \(interface)")
        }
    }

    @Test func theLoopEndsWhereItStarts() {
        for (start, end) in zip(DockBars.levels(at: 0), DockBars.levels(at: 1)) {
            #expect(abs(start - end) < 0.001)
        }
    }
}
