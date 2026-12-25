import SwiftUI

extension View {
    /// `picture` behind this head of a page, out to the page's edges: up to the window's top and out under the
    /// sidebar and Up Next. Pulled down past its top, the page takes the picture with it, stretched.
    func heroPicture(@ViewBuilder _ picture: () -> some View) -> some View {
        modifier(HeroPicture(picture: picture()))
    }
}

private struct HeroPicture<Picture: View>: ViewModifier {
    let picture: Picture
    @Environment(\.pageMargins) private var margins
    @Environment(\.pageTop) private var pageTop

    func body(content: Content) -> some View {
        content.background {
            picture
                .visualEffect { [pageTop] picture, place in
                    let gap = max(0, place.frame(in: .scrollView(axis: .vertical)).minY + pageTop)
                    return picture.scaleEffect(1 + gap / max(1, place.size.height), anchor: .bottom)
                }
                .padding(.top, -pageTop)
                .padding(.leading, -margins.leading - 4)   // 4: the page's own, around everything on it
                .padding(.trailing, -margins.trailing - 4)
                .accessibilityHidden(true)
        }
    }
}
