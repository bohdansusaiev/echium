import SwiftUI

/// The ground of what stands at the window's side, the sidebar and Up Next. On macOS 27 it's glass from the
/// window's top to its bottom, the page still going by under it, with a line where the page begins, as the system's
/// own sidebars are; before that, and while the sidebar peeks out over the page, a panel floating just inside the
/// window's edges.
struct SidebarSurface: ViewModifier {
    var floats = WindowChrome.sidebarFloats
    /// Where the page is.
    var pageEdge = Alignment.trailing
    @AppStorage("liquidGlass") private var liquidGlass = true
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    func body(content: Content) -> some View {
        if floats {
            content.modifier(PlayerSurface(cornerRadius: WindowChrome.sidebarCornerRadius))
        } else if #available(macOS 26, *), liquidGlass, !reduceTransparency {
            content
                .background {
                    // Glass draws a bright rim all round itself: out of sight here, as the system's sidebars have none.
                    Color.clear.glassEffect(.regular, in: .rect).padding(-Self.rim).clipShape(.rect)
                }
                .overlay(alignment: pageEdge) { SidebarEdge() }
        } else {
            content.background(.windowBackground)
                .overlay(alignment: pageEdge) { SidebarEdge() }
        }
    }

    /// How far in from its edge glass is brighter.
    private static let rim: CGFloat = 12
}

/// The line where the page begins: a pixel wide, as the system's is.
struct SidebarEdge: View {
    @Environment(\.displayScale) private var displayScale

    var body: some View {
        Rectangle().fill(.separator).frame(width: 1 / displayScale).accessibilityHidden(true)
    }
}

/// Words on glass or a wash of color: white in the dark, as in the system's sidebars, where `.primary` is greyer.
struct TextOnGlass: ShapeStyle {
    func resolve(in environment: EnvironmentValues) -> some ShapeStyle {
        environment.colorScheme == .dark ? AnyShapeStyle(.white) : AnyShapeStyle(.primary)
    }
}

/// A sidebar row's measures at the size chosen in System Settings › Appearance › Sidebar icon size: each 2 pt taller
/// than the system's own sidebars have it, for an easier row to hit.
struct SidebarRowMetrics {
    let height: CGFloat, text: CGFloat, icon: CGFloat, iconWidth: CGFloat

    init(_ size: SidebarRowSize) {
        (height, text, icon, iconWidth) = switch size {
        case .small: (26, 11.6, 13.5, 18)
        case .large: (42, 15.6, 19.5, 26)
        default: (34, 13.6, 16.5, 22)
        }
    }
}

/// A sidebar row's icon, in the accent; grey while another window is in use, as the system's go.
struct SidebarIcon: View {
    let name: String
    /// On the accent, while songs are dragged over the row.
    var isOnAccent = false
    @Environment(\.sidebarRowSize) private var rowSize
    @Environment(\.appearsActive) private var appearsActive

    var body: some View {
        let metrics = SidebarRowMetrics(rowSize)
        symbol(metrics)
            .foregroundStyle(isOnAccent ? AnyShapeStyle(OnAccent()) : appearsActive ? AnyShapeStyle(.tint)
                             : AnyShapeStyle(.tertiary))
            .frame(width: metrics.iconWidth)
            .accessibilityHidden(true)
    }

    @ViewBuilder private func symbol(_ metrics: SidebarRowMetrics) -> some View {
        if name == Self.compass {
            Compass().fill(style: FillStyle(eoFill: true))
                .frame(width: metrics.icon * 1.17, height: metrics.icon * 1.17)
        } else {
            Image(systemName: name).font(.system(size: metrics.icon))
        }
    }

    /// Explore's. Drawn here: SF Symbols' compass may only stand for Safari.
    static let compass = "compass"
}

/// A ring and its needle, on a 20-point grid; to be filled even-odd.
private struct Compass: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path(ellipseIn: CGRect(x: 1.6, y: 1.6, width: 16.8, height: 16.8))
            .strokedPath(StrokeStyle(lineWidth: 1.5))
        path.addLines([CGPoint(x: 14.2, y: 5.8), CGPoint(x: 11.8, y: 11.8), CGPoint(x: 5.8, y: 14.2),
                       CGPoint(x: 8.2, y: 8.2)])
        path.closeSubpath()
        path.addEllipse(in: CGRect(x: 8.9, y: 8.9, width: 2.2, height: 2.2))
        return path.applying(
            CGAffineTransform(translationX: rect.minX, y: rect.minY).scaledBy(x: rect.width / 20, y: rect.height / 20))
    }
}

/// The keyboard reaches a row only with keyboard navigation on (System Settings › Keyboard). Without it macOS still
/// left the focus on one when a page went, with a ring around it, and Space pressed the row instead of Play.
struct FocusedByKeyboardAlone: ViewModifier {
    func body(content: Content) -> some View {
        if NSApp?.isFullKeyboardAccessEnabled == true { content } else { content.focusable(false) }
    }
}

/// The sidebar goes as the window gets too narrow for it and the page, and is back once there's room, as Mail's
/// does. Asked for while it's narrow, it widens the window.
struct SidebarFitsWindow: ViewModifier {
    /// The narrowest window with room for the sidebar, and without it: the page has about as much either
    /// way.
    static let roomForSidebar: CGFloat = 980
    /// With Up Next at the other side as well, and the floating bar between them.
    static let roomBesideUpNext: CGFloat = 1090
    static let minWindowWidth: CGFloat = 880

    let windowWidth: CGFloat
    var room = Self.roomForSidebar
    @Binding var showsSidebar: Bool
    /// Hidden by the window, not by the person: it comes back on its own.
    @State private var wentForRoom = false

    private var isNarrow: Bool { windowWidth < room }

    func body(content: Content) -> some View {
        content
            .onChange(of: isNarrow, initial: true) {
                if isNarrow, showsSidebar {
                    wentForRoom = true
                    showsSidebar = false
                } else if !isNarrow, wentForRoom {
                    wentForRoom = false
                    showsSidebar = true
                }
            }
            .onChange(of: showsSidebar) {
                guard showsSidebar else { return }
                wentForRoom = false
                if isNarrow { MainWindow.widen(to: room) }
            }
    }
}
