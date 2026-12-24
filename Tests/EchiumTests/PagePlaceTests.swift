import Foundation
import Testing
@testable import Echium

@MainActor struct PagePlaceTests {
    /// macOS 26 scrolls a page 58 pt further than asked, as far as the page goes: Back ended that much too low.
    @Test(arguments: [(60, 100), (9674, 20_000), (30, 40), (87, 146)], [0, 58] as [CGFloat])
    func backEndsWhereItWas(_ page: (left: CGFloat, end: CGFloat), further: CGFloat) {
        let place = PagePlace()
        _ = place.moved(to: page.left, grew: false)
        place.comeBack()
        var asked: CGFloat? = place.goal, at: CGFloat = 0, tries = 0
        while let y = asked, tries < 10 {
            at = min(max(0, y + further), page.end)
            asked = place.moved(to: at, grew: false)
            tries += 1
        }
        #expect(abs(at - page.left) <= 1, "left at \(page.left), back at \(at) after \(tries)")
    }

    /// A page still coming in is shorter than where it was left: it's tried again as it grows.
    @Test func aPageThatGrowsIsTriedAgain() {
        let place = PagePlace()
        _ = place.moved(to: 900, grew: false)
        place.comeBack()
        #expect(place.moved(to: 400, grew: false) == nil)
        #expect(place.moved(to: 400, grew: true) == 900)
        #expect(place.moved(to: 900, grew: true) == nil)
        #expect(place.goal == nil && place.offset == 900)
    }
}
