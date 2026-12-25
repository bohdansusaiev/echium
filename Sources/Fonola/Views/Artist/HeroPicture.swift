import SwiftUI

extension View {
    /// `picture` behind this head of a page, out to the page's edges: up under the top bar and out under the
    /// sidebar and Up Next. Pulled down past its top, the page takes the picture with it, stretched.
    func heroPicture(@ViewBuilder _ picture: () -> some View) -> some View {
        modifier(HeroPicture(picture: picture()))
    }
}

private struct HeroPicture<Picture: View>: ViewModifier {
    /// From the window's top to where a page starts, below the top bar (`RootView`).
    private static var above: CGFloat { WindowChrome.barHeight + WindowChrome.panelGap }
    let picture: Picture
    @Environment(\.pageMargins) private var margins

    func body(content: Content) -> some View {
        content.background {
            picture
                .visualEffect { [above = Self.above] picture, place in
                    let gap = max(0, place.frame(in: .scrollView(axis: .vertical)).minY + above)
                    return picture.scaleEffect(1 + gap / max(1, place.size.height), anchor: .bottom)
                }
                .padding(.top, -Self.above)
                .padding(.leading, -margins.leading - 4)   // 4: the page's own, around everything on it
                .padding(.trailing, -margins.trailing - 4)
                .accessibilityHidden(true)
        }
    }
}
