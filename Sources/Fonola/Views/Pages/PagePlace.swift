import SwiftUI

/// How far down a page is scrolled, kept with its visit. Not observed: scrolling updates nothing.
@MainActor final class PagePlace {
    static var trace: [String] = []
    var offset: CGFloat = 0
    /// Where the page was when it was left, until it's back there to stay, scrolled by hand, or two seconds are up.
    private(set) var goal: CGFloat?
    /// What to ask for to get to `goal`: less than it where macOS goes further than asked.
    private var target: CGFloat = 0
    private var until = Date.distantPast
    /// How often it may still be put right once it's there; nil before.
    private var corrections: Int?

    /// The page is about to show again.
    func comeBack() {
        goal = offset > 0 ? offset : nil
        target = offset
        until = .now.addingTimeInterval(2)
        corrections = nil
    }

    func isScrolledByHand() { goal = nil }

    /// The page is at `offset` now, `inset` of it under the bar, and may have grown; where to scroll it, if it isn't
    /// back yet and that may help.
    func moved(to offset: CGFloat, inset: CGFloat, grew: Bool) -> CGFloat? {
        Self.trace.append("\(offset) of \(goal ?? -1) under \(inset) grew \(grew) left \(corrections ?? -1)")
        guard let goal, Date.now < until else { return leave(at: offset) }
        let miss = offset - goal
        if abs(miss) <= 1 {
            self.offset = offset
            // macOS 26 scrolls again a moment later, by then counting from under the bar: that much too far.
            if corrections == nil { (corrections, until) = (10, .now.addingTimeInterval(1)) }
            return nil
        }
        guard let left = corrections else {   // not there yet: tried again as more of the page comes
            return grew && miss < 0 ? target : nil
        }
        if inset == 0, offset == 0 { return nil }   // macOS 26 says so for a moment, before the page is laid out
        guard left > 0, abs(miss) <= inset + 1 else { return leave(at: offset) }
        corrections = left - 1
        target -= miss
        return target
    }

    private func leave(at offset: CGFloat) -> CGFloat? {
        goal = nil
        self.offset = offset
        return nil
    }
}

/// The place of the page that shows, for whichever one that is.
@MainActor final class PagePlaces {
    private(set) var page: AnyHashable?
    private(set) var current = PagePlace()
    /// The one of the page before.
    private(set) var previous = PagePlace()

    /// `page`'s, a new one at the top if it wasn't this page that showed.
    func place(of page: AnyHashable) -> PagePlace {
        if self.page != page { show(page, at: PagePlace()) }
        return current
    }

    func show(_ page: AnyHashable, at place: PagePlace) {
        (self.page, current, previous) = (page, place, current)
    }
}

extension EnvironmentValues {
    @Entry var pagePlace: PagePlace?
}

extension View {
    /// For a page's own scroll view: Back and Forward find it where it was left.
    func keepsPlace() -> some View { modifier(KeepsPlace()) }
}

private struct KeepsPlace: ViewModifier {
    private struct Extent: Equatable {
        var offset: CGFloat, height: CGFloat, inset: CGFloat
    }

    @Environment(\.pagePlace) private var place
    @State private var position = ScrollPosition()

    func body(content: Content) -> some View {
        content
            .scrollPosition($position)
            .onScrollGeometryChange(for: Extent.self) {
                Extent(offset: $0.contentOffset.y + $0.contentInsets.top, height: $0.contentSize.height,
                       inset: $0.contentInsets.top)
            } action: { old, new in
                if let y = place?.moved(to: new.offset, inset: new.inset, grew: new.height != old.height) {
                    position.scrollTo(y: y)
                }
            }
            .onScrollPhaseChange { _, phase in if phase == .interacting { place?.isScrolledByHand() } }
            .onAppear { if let goal = place?.goal { position.scrollTo(y: goal) } }
    }
}
