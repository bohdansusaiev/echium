import SwiftUI
import Testing
@testable import Fonola

/// The Dock icon while a song plays: the still one unless the moving one is picked.
struct DockIconTests {
    @Test func theNotesMoveOnlyWhenPicked() {
        let defaults = MemoryDefaults()
        #expect(PlayingIcon.chosen(in: defaults) == .still)
        for icon in PlayingIcon.allCases {
            defaults.set(icon.rawValue, forKey: PlayingIcon.key)
            #expect(PlayingIcon.chosen(in: defaults) == icon)
        }
        defaults.set("playBadge", forKey: PlayingIcon.key)   // an option until 0.1.1
        #expect(PlayingIcon.chosen(in: defaults) == .still)
    }

    /// Through the whole loop, and at every strength on the way in and out.
    @Test(arguments: [0, 0.3, 0.7, 1])
    func theNotesNeverTouchEachOtherOrTheEdge(strength: Double) {
        let inside = CGRect(x: 40, y: 40, width: 944, height: 944)
        for step in 0..<DockNotes.frameCount {
            let moment = Double(step) / Double(DockNotes.frameCount)
            let notes = zip(DockNotes.places, DockNotes.shifts(at: moment, strength: strength)).map { place, shift in
                DockNotes.outline(of: place).applying(DockNotes.move(place, by: shift))
            }
            #expect(notes.allSatisfy { inside.contains($0.boundingRect) })
            // 16 of the grid's points apart, at least: two pixels in the Dock.
            let wide = notes.map { $0.union($0.strokedPath(StrokeStyle(lineWidth: 16))) }
            for (one, other) in [(0, 1), (1, 2), (0, 2)] {
                #expect(!wide[one].cgPath.intersects(wide[other].cgPath), "\(one) and \(other) at \(moment)")
            }
        }
    }

    /// Older versions saved the pick by these names, when the icon was three bars.
    @Test func keepsWhatWasPickedBefore() {
        #expect(PlayingIcon(rawValue: "movingBars") == .moving)
        #expect(PlayingIcon(rawValue: "stillBars") == .still)
    }

    @Test func followsTheDocksLightAndDarkIcons() {
        let defaults = MemoryDefaults()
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
        for (first, last) in zip(DockNotes.shifts(at: 0), DockNotes.shifts(at: 1)) {
            #expect(abs(first.down - last.down) < 0.001 && abs(first.lean - last.lean) < 0.001)
        }
    }

    @Test func theNotesEaseInAndBackToRest() {
        #expect(DockNotes.shifts(at: 0.4, strength: 0).allSatisfy { abs($0.down) < 0.001 && abs($0.lean) < 0.001 })
        var strength = 0.0
        for goal in [1.0, 0] {
            for _ in 0..<7 { strength = DockIcon.eased(strength, towards: goal) }
            #expect(strength == goal)
            #expect(DockIcon.eased(strength, towards: goal) == goal)
        }
    }
}
