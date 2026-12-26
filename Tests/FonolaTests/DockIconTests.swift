import SwiftUI
import Testing
import WidgetShared
@testable import Fonola

/// The Dock icon while a song plays: the still one unless the moving one is picked.
struct DockIconTests {
    @Test func theRecordTurnsOnlyWhenPicked() {
        let defaults = MemoryDefaults()
        #expect(PlayingIcon.chosen(in: defaults) == .still)
        for icon in PlayingIcon.allCases {
            defaults.set(icon.rawValue, forKey: PlayingIcon.key)
            #expect(PlayingIcon.chosen(in: defaults) == icon)
        }
        defaults.set("playBadge", forKey: PlayingIcon.key)   // an option until 0.1.1
        #expect(PlayingIcon.chosen(in: defaults) == .still)
    }

    /// The light is drawn in the record alone, which leaves the arm its gap all the way along.
    @Test func theRecordStaysClearOfTheArm() {
        let record = RecordPlayer.cutRecord()
        #expect(!record.cgPath.intersects(RecordPlayer.arm(wider: 39).cgPath))
        #expect(record.cgPath.intersects(RecordPlayer.arm(wider: 41).cgPath))
        #expect(CGRect(x: 155, y: 155, width: 714, height: 714).contains(record.boundingRect))
    }

    /// Off the record, the arm takes nothing out of it, nor does the dot for an update: a full circle, the same
    /// whichever way it's turned.
    @MainActor
    @Test(arguments: [false, true])
    func theMenuBarsRecordIsRound(badged: Bool) throws {
        let image = AppMark.image(isPlaying: false, badged: badged)
        let picture = try #require(NSBitmapImageRep(
            bitmapDataPlanes: nil, pixelsWide: 36, pixelsHigh: 36, bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true,
            isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0))
        picture.size = image.size
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: picture)
        image.draw(in: NSRect(origin: .zero, size: image.size))
        NSGraphicsContext.restoreGraphicsState()
        func ink(_ across: Int, _ down: Int) -> Double {
            Double(picture.colorAt(x: across, y: down + 6)?.alphaComponent ?? 0)
        }
        #expect(ink(5, 14) > 0.99 && ink(14, 14) > 0.99 && ink(11, 14) < 0.01)   // the record, its dot, its hole
        for down in 0..<28 {
            for across in 0..<28 where hypot(Double(across) - 13.5, Double(down) - 13.5) < 14.5 {
                let here = ink(across, down)
                for other in [ink(27 - across, down), ink(across, 27 - down), ink(down, across)] {
                    #expect(abs(here - other) < 0.03, "\(across), \(down)")
                }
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
        for angle in stride(from: 0.0, to: 180, by: 7) {
            #expect(abs(DockRecord.glow(at: angle) - DockRecord.glow(at: angle + 180)) < 0.001)
        }
        #expect(DockRecord.glow(at: 0) == 1 && DockRecord.glow(at: 90) == 0)
    }

    @Test func theRecordPicksUpSpeedAndSlowsToAStop() {
        var speed = 0.0
        for (goal, frames) in [(1.0, 12), (0, 25)] {
            for _ in 0...frames { speed = DockIcon.eased(speed, towards: goal) }
            #expect(speed == goal)
            #expect(DockIcon.eased(speed, towards: goal) == goal)
            #expect(DockIcon.smooth(goal) == goal)
        }
    }
}
