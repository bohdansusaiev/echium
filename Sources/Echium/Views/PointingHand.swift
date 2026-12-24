import SwiftUI

extension View {
    /// The pointing hand over a link, a cover or a button that can be clicked. Song rows, the sidebar's rows and
    /// Settings keep the arrow, as lists and controls have it on a Mac.
    func pointingHand() -> some View { modifier(PointingHand()) }
}

private struct PointingHand: ViewModifier {
    @Environment(\.isEnabled) private var isEnabled

    func body(content: Content) -> some View { content.pointerStyle(isEnabled ? .link : nil) }
}
