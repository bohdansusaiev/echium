import SwiftUI

/// How far down a page is scrolled, kept with its visit. Not observed: scrolling updates nothing.
@MainActor final class PagePlace {
    var offset: CGFloat = 0
    /// Where the page was when it was left, until it's back there, scrolled by hand, or two seconds are up.
    private(set) var goal: CGFloat?
    /// What to ask for to get to `goal`: less than it where macOS goes further than asked.
    private var target: CGFloat = 0
    private var until = Date.distantPast

    /// The page is about to show again.
    func comeBack() {
        goal = offset > 0 ? offset : nil
        target = offset
        until = .now.addingTimeInterval(2)
    }

    func isScrolledByHand() { goal = nil }

    /// The page is at `offset` now, and may have grown; where to scroll it, if it isn't back yet and that may help.
    func moved(to offset: CGFloat, grew: Bool) -> CGFloat? {
        guard let goal, abs(offset - goal) > 1, Date.now < until else {
            goal = nil
            self.offset = offset
            return nil
        }
        if offset > goal {
            // Too far down: macOS 26 counts from under the bar, without saying how high that is. Less by the miss.
            target -= offset - goal
            return target
        }
        return grew ? target : nil   // more of the page has come: it may reach by now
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
        var offset: CGFloat, height: CGFloat
    }

    @Environment(\.pagePlace) private var place
    @State private var position = ScrollPosition()

    func body(content: Content) -> some View {
        content
            .scrollPosition($position)
            .onScrollGeometryChange(for: Extent.self) {
                Extent(offset: $0.contentOffset.y + $0.contentInsets.top, height: $0.contentSize.height)
            } action: { old, new in
                if let y = place?.moved(to: new.offset, grew: new.height != old.height) { position.scrollTo(y: y) }
            }
            .onScrollPhaseChange { _, phase in if phase == .interacting { place?.isScrolledByHand() } }
            .onAppear { if let goal = place?.goal { position.scrollTo(y: goal) } }
    }
}
