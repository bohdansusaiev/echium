import SwiftUI
import YTMKit

/// Up Next, at the window's side from its top to its bottom, as the sidebar is at the other: what keeps the music
/// going, where the queue came from, the playing song, then what plays next. Click a song to jump to it, drag to
/// reorder. The player's own button closes it.
struct UpNextView: View {
    /// Where the player has no button for it.
    var close: (() -> Void)?
    /// Full screen: what's in it moves down with the menu bar, its glass staying at the top.
    var reveal: FullScreenReveal?

    var body: some View {
        UpNextQueue(close: close, showsCurrent: true)
            .followsMenuBar(reveal)
            .modifier(SidebarSurface(pageEdge: .leading))
            .geometryGroup()   // a cover that loads as the panel slides in comes along with it
    }
}

/// What's in it: the window's and Now Playing's are one list, with one behaviour.
struct UpNextQueue: View {
    var close: (() -> Void)?
    /// Now Playing shows the playing song large already.
    var showsCurrent = false
    @Environment(Player.self) private var player
    @State private var isScrolled = false

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            VStack(alignment: .leading, spacing: 0) {
                QueueSwitches()
                    .background { Color.clear.padding(-WindowChrome.panelGap).titleBarArea() }
                heading.padding(EdgeInsets(top: 12, leading: 8, bottom: 6, trailing: 0))
                if showsCurrent, let current = player.current {
                    QueueRow(item: current, isCurrent: true)
                        .songDrag { [Track(current)] }
                        .padding(.bottom, 4)
                }
            }
            .padding(.horizontal, 12)
            .padding(.top, WindowChrome.buttonsLine - WindowChrome.sidebarInset - QueueSwitches.height / 2)
            .overlay(alignment: .bottom) { Divider().opacity(isScrolled ? 1 : 0) }
            UpcomingList(isScrolled: $isScrolled)
                .contentMargins(.horizontal, 12, for: .scrollContent)
                .contentMargins(.bottom, 12, for: .scrollContent)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .overlay {
            if player.queue.isEmpty {
                ContentUnavailableView("Nothing queued", systemImage: "text.alignleft",
                                       description: Text("Songs you play show up here."))
            }
        }
    }

    private var heading: some View {
        HStack(spacing: 2) {
            VStack(alignment: .leading, spacing: 1) {
                Text("Up Next").font(.title3.bold()).accessibilityAddTraits(.isHeader)
                if let source = player.source {
                    Text("From \(source)").font(.callout).foregroundStyle(.secondary).lineLimit(1)
                }
            }
            Spacer(minLength: 8)
            Button("Clear", action: player.clearUpcoming)
                .buttonStyle(ClearQueueStyle())
                .disabled((player.index ?? -1) + 1 >= player.queue.count)
                .help("Clear what plays next")
            UpNextMenu()
            if let close {
                Button("Close Up Next", systemImage: "xmark", action: close)
                    .labelStyle(.iconOnly)
                    .buttonStyle(GlyphButtonStyle(size: 28))
                    .help("Close Up Next (⌥⌘U)")
            }
        }
    }
}

/// Words in the accent, a soft capsule under the pointer.
private struct ClearQueueStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled
    @State private var hovering = false

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .fontWeight(.medium)
            .foregroundStyle(isEnabled ? AnyShapeStyle(.tint) : AnyShapeStyle(.tertiary))
            .padding(.horizontal, 9)
            .frame(height: 28)
            .background(hovering && isEnabled ? AnyShapeStyle(.fill.quaternary) : AnyShapeStyle(.clear), in: .capsule)
            .opacity(configuration.isPressed ? 0.7 : 1)
            .contentShape(.capsule)
            .pointingHand()
            .onHover { hovering = $0 }
    }
}
