import SwiftUI

/// Up Next, Lyrics, Comments and Related, in Now Playing's title bar. The one that shows,
/// clicked again, closes the panel.
struct NowPlayingTabs: View {
    @Binding var tab: NowPlayingTab
    @Binding var showsPanel: Bool

    var body: some View {
        HStack(spacing: 2) {
            ForEach(NowPlayingTab.allCases) { item in
                let selected = showsPanel && tab == item
                Button {
                    withMotion(NowPlayingView.panelMotion) {
                        if selected {
                            showsPanel = false
                        } else {
                            tab = item
                            showsPanel = true
                        }
                    }
                } label: {
                    // As wide chosen as not, or the others would move over each time.
                    Text(item.title).fontWeight(.semibold).hidden()
                        .overlay { Text(item.title).fontWeight(selected ? .semibold : .medium).fixedSize() }
                        .font(.system(size: 13))
                        .foregroundStyle(selected ? .white : .white.opacity(0.75))
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                        .background(selected ? .white.opacity(0.22) : .clear, in: .capsule)
                        .contentShape(.capsule)
                }
                .buttonStyle(.plain)
                .pointingHand()
                .accessibilityAddTraits(selected ? .isSelected : [])
            }
        }
        .padding(3)
        .background(.white.opacity(0.1), in: .capsule)
        .geometryGroup()   // they move over for the panel as one: the word clicked went ahead of the others
    }
}

/// The ground of Now Playing's panel: a darker pane over the artwork, to the window's edge on macOS 27, a line where it
/// begins; before that, floating just inside it, as the sidebar does.
struct NowPlayingPanelGround: ViewModifier {
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.colorSchemeContrast) private var contrast

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: WindowChrome.sidebarFloats ? WindowChrome.sidebarCornerRadius : 0)
        content
            .background(fill)
            .clipShape(shape)
            .overlay {
                if WindowChrome.sidebarFloats, contrast == .increased { shape.strokeBorder(.white.opacity(0.3)) }
            }
            .overlay(alignment: .leading) { if !WindowChrome.sidebarFloats { SidebarEdge() } }
    }

    private var fill: Color {
        if reduceTransparency { return Color(white: 0.12) }
        return .black.opacity(contrast == .increased ? 0.55 : 0.3)
    }
}
