import Foundation
import Testing
@testable import Fonola

@MainActor struct PagePlaceTests {
    /// macOS 26 puts the page where it was, then scrolls it again, counting from under the bar: Back ended 58 pt too low.
    @Test(arguments: [(60, 100), (9674, 20_000), (30, 40), (87, 146)], [0, 58] as [CGFloat])
    func backEndsWhereItWas(_ page: (left: CGFloat, end: CGFloat), further: CGFloat) {
        let place = PagePlace()
        _ = place.moved(to: page.left, inset: 58, grew: false)
        place.comeBack()
        #expect(place.moved(to: page.left, inset: 58, grew: true) == nil)
        #expect(place.moved(to: 0, inset: 0, grew: false) == nil, "not laid out yet: no scrolling away")
        var at = min(page.left + further, page.end)   // macOS's second go
        for _ in 0..<10 {
            guard let y = place.moved(to: at, inset: 58, grew: false) else { break }
            at = min(max(0, y + further), page.end)
        }
        #expect(abs(at - page.left) <= 1, "left at \(page.left), back at \(at)")
        #expect(abs(place.offset - page.left) <= 1)
    }

    /// As macOS 26.7 says it: there, at the top for a moment, then as much too far as the bar is high.
    @Test func aMomentAtTheTopIsntScrollingAway() {
        let place = PagePlace()
        _ = place.moved(to: 122.8, inset: 58, grew: false)
        place.comeBack()
        #expect(place.moved(to: 123, inset: 58, grew: false) == nil)
        #expect(place.moved(to: 0, inset: 58, grew: false) == nil)
        let asked = place.moved(to: 181, inset: 58, grew: false) ?? 0
        #expect(abs(asked - 64.6) < 0.01, "put right")
        #expect(place.moved(to: 122.8, inset: 58, grew: false) == nil)
        #expect(abs(place.offset - 122.8) <= 1)
    }

    /// A page still coming in is shorter than where it was left: it's tried again as it grows.
    @Test func aPageThatGrowsIsTriedAgain() {
        let place = PagePlace()
        _ = place.moved(to: 900, inset: 58, grew: false)
        place.comeBack()
        #expect(place.moved(to: 400, inset: 58, grew: false) == nil)
        #expect(place.moved(to: 400, inset: 58, grew: true) == 900)
        #expect(place.moved(to: 900, inset: 58, grew: true) == nil)
        #expect(place.offset == 900)
    }

    /// Scrolled on right after Back, it stays where it was put.
    @Test func aPageScrolledOnIsLeftAlone() {
        let place = PagePlace()
        _ = place.moved(to: 900, inset: 58, grew: false)
        place.comeBack()
        _ = place.moved(to: 900, inset: 58, grew: true)
        place.isScrolledByHand()
        #expect(place.moved(to: 940, inset: 58, grew: false) == nil)
        place.comeBack()
        _ = place.moved(to: 940, inset: 58, grew: true)
        #expect(place.moved(to: 1300, inset: 58, grew: false) == nil, "a page down, by a key")
        #expect(place.offset == 1300 && place.goal == nil)
    }
}
