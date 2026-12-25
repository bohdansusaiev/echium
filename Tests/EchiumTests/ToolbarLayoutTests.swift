import SwiftUI
import CoreGraphics
import Testing
@testable import Echium

@MainActor
struct ToolbarLayoutTests {
    @Test func compactToolbarAtMinimumWindowWidth() {
        let windowWidth: CGFloat = 980
        let barWidth = windowWidth - 260 - 24
        let compactFixedWidth: CGFloat = 434

        #expect(barWidth < TopBar.compactThreshold)
        #expect(barWidth - compactFixedWidth >= 240)
    }

    @Test func fullToolbarAtCompactThreshold() {
        let fullFixedWidth: CGFloat = 530

        #expect(TopBar.compactThreshold - fullFixedWidth >= 240)
    }

    @Test func hiddenSidebarExpandsToolbarToFullMode() {
        let windowWidth: CGFloat = 980
        let barWidth = windowWidth - 16 - 16 - TopBar.hiddenSidebarLeadingInset

        #expect(16 + TopBar.hiddenSidebarLeadingInset == 150)
        #expect(barWidth >= TopBar.compactThreshold)
    }

    /// The narrowest window has no sidebar, and as much room for the bar as the narrowest with one.
    @Test func theNarrowestWindowHasRoomForItsBar() {
        let withSidebar = SidebarFitsWindow.roomForSidebar - 260 - 24
        let without = SidebarFitsWindow.minWindowWidth - 16 - 16 - TopBar.hiddenSidebarLeadingInset
        #expect(without >= withSidebar)
    }

    @Test func topBarBackdropCentersOnTrafficLights() {
        #expect(WindowChrome.barHeight == 52)
        #expect(WindowChrome.topInset + WindowChrome.toolbarHeight / 2 == WindowChrome.barHeight / 2)
    }

    /// Over the playhead for most of the song, and at the bar's own end as it ends, soft edge and all: it stopped short.
    @Test func theFloatingBarIsFullWhenTheSongEnds() {
        for width in [612.0, 865, 1240, 1900] {
            let width = CGFloat(width), line = 48...(width - 50)
            #expect(BarFill.front(at: 0, line: line, width: width) == 48)
            #expect(abs(BarFill.front(at: 0.5, line: line, width: width) - (48 + (width - 98) / 2)) < 1)
            #expect(BarFill.front(at: 1, line: line, width: width) - BarFill.softness == width)
            #expect(BarFill.front(at: 0.999, line: line, width: width) - BarFill.softness > width - 3)
        }
    }

    /// Any cover's color under the bar's words, on glass as light or dark as it gets by itself.
    @Test(arguments: [ColorScheme.light, .dark]) func wordsReadOnAnyCoversColor(scheme: ColorScheme) {
        func mix(_ over: Double, _ under: Double, _ part: Double) -> Double { over * part + under * (1 - part) }
        let glass = scheme == .light ? 0.95 : 0.16, word = scheme == .light ? 0.0 : 1.0
        let shades = [0, 0.25, 0.5, 0.75, 1]
        for red in shades { for green in shades { for blue in shades {
            let toned = ArtworkRGB(red: red, green: green, blue: blue).toned(for: scheme), part = ArtworkRGB.fillOpacity
            let under = [toned.red, toned.green, toned.blue].map { mix($0, glass, part) }
            let quiet = under.map { mix(word, $0, scheme == .light ? 0.72 : 0.75) }   // QuietOnGlass
            let words = ArtworkRGB(red: quiet[0], green: quiet[1], blue: quiet[2])
            let fill = ArtworkRGB(red: under[0], green: under[1], blue: under[2])
            #expect(words.contrastRatio(against: fill.relativeLuminance) >= 4.5, "\(red) \(green) \(blue)")
        } } }
    }
}
