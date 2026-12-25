import Foundation
import Testing
@testable import Echium

/// The Dock icon while a song plays: the still one unless the moving one is picked.
struct DockIconTests {
    @Test func theNoteMovesOnlyWhenPicked() throws {
        let defaults = try #require(UserDefaults(suiteName: "echium-tests-\(UUID())"))
        #expect(PlayingIcon.chosen(in: defaults) == .still)
        for icon in PlayingIcon.allCases {
            defaults.set(icon.rawValue, forKey: PlayingIcon.key)
            #expect(PlayingIcon.chosen(in: defaults) == icon)
        }
        defaults.set("playBadge", forKey: PlayingIcon.key)   // an option until 0.1.1
        #expect(PlayingIcon.chosen(in: defaults) == .still)
    }

    @Test func theNoteStaysInsideTheIconAndTheHillsUnderIt() {
        for step in 0..<100 {
            let pose = DockNote.pose(at: Double(step) / 100)
            #expect((-61...0.001).contains(pose.note))
            #expect(pose.hills.allSatisfy { abs($0) < 33 })
        }
    }

    /// Older versions saved the pick by these names, when the icon was three bars.
    @Test func keepsWhatWasPickedBefore() {
        #expect(PlayingIcon(rawValue: "movingBars") == .moving)
        #expect(PlayingIcon(rawValue: "stillBars") == .still)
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

    @Test func theLoopStartsAndEndsAsTheIconIs() {
        for moment in [0.0, 1] {
            let pose = DockNote.pose(at: moment)
            #expect(abs(pose.note) < 0.001)
            #expect(pose.hills.allSatisfy { abs($0) < 0.001 })
        }
    }
}
