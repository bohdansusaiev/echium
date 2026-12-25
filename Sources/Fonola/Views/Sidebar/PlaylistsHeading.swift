import SwiftUI

/// The sidebar's Playlists heading, as in the design: small secondary Refresh and + (New Playlist) buttons at its
/// end that show under the pointer, with the keyboard on one, while refreshing, or always with VoiceOver or Switch
/// Control. A click on it folds the playlists away; its arrow
/// shows with the buttons.
struct PlaylistsHeading: View {
    @Binding var showsPlaylists: Bool
    let newPlaylist: () -> Void
    @Environment(Account.self) private var account
    @Environment(\.accessibilityVoiceOverEnabled) private var voiceOver
    @Environment(\.accessibilitySwitchControlEnabled) private var switchControl
    @State private var hovering = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @FocusState private var focus: Control?

    private enum Control { case fold, refresh, new }

    private var showsControls: Bool {
        hovering || focus != nil || account.isRefreshingPlaylists || voiceOver || switchControl
    }

    var body: some View {
        HStack(spacing: 2) {
            Text("Playlists")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.secondary)
                .accessibilityAddTraits(.isHeader)
            Spacer(minLength: 0)
            Group {
                Button(account.isRefreshingPlaylists ? "Refreshing Playlists" : "Refresh Playlists",
                       systemImage: "arrow.clockwise", action: refresh)
                    .buttonStyle(HeadingButtonStyle(hidesIcon: account.isRefreshingPlaylists))
                    .focused($focus, equals: .refresh)
                    .help("Refresh Playlists (⌘R)")
                    .overlay {   // over the button, not in it: VoiceOver would lose the button while it spins
                        if account.isRefreshingPlaylists {
                            ProgressView().controlSize(.mini).allowsHitTesting(false).accessibilityHidden(true)
                        }
                    }
                Button("New Playlist", systemImage: "plus", action: newPlaylist)
                    .buttonStyle(HeadingButtonStyle())
                    .focused($focus, equals: .new)
                    .help("New Playlist")
            }
            .labelStyle(.iconOnly)
            .opacity(showsControls ? 1 : 0)
            Button(showsPlaylists ? "Hide Playlists" : "Show Playlists", systemImage: "chevron.right", action: fold)
                .buttonStyle(HeadingButtonStyle(hidesIcon: !showsControls, turn: showsPlaylists ? .degrees(90) : .zero))
                .labelStyle(.iconOnly)
                .focused($focus, equals: .fold)
                .help(showsPlaylists ? "Hide Playlists" : "Show Playlists")
        }
        .modifier(SidebarHeadingShape())
        .contentShape(.rect)
        .onTapGesture(perform: fold)
        .onHover { hovering = $0 }
    }

    private func fold() {
        withAnimation(reduceMotion ? nil : .snappy(duration: 0.2)) { showsPlaylists.toggle() }
    }

    private func refresh() { Task { await account.refreshPlaylists() } }
}

/// Where a sidebar heading sits, as in the system's own sidebars (Music's too, measured on macOS 27): close to the rows
/// it names, its words a little outside their icons.
struct SidebarHeadingShape: ViewModifier {
    func body(content: Content) -> some View {
        content.frame(height: 18).padding(EdgeInsets(top: 12, leading: 4, bottom: 0, trailing: 0))
    }
}

private struct HeadingButtonStyle: ButtonStyle {
    var hidesIcon = false
    var turn = Angle.zero
    @State private var hovering = false

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .rotationEffect(turn)
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(hidesIcon ? AnyShapeStyle(.clear) : AnyShapeStyle(hovering ? .primary : .secondary))
            .opacity(configuration.isPressed ? 0.6 : 1)
            .frame(width: 20, height: 20)
            .background(hovering ? AnyShapeStyle(.fill.quaternary) : AnyShapeStyle(.clear), in: .rect(cornerRadius: 6))
            .contentShape(.rect(cornerRadius: 6))
            .pointingHand()
            .onHover { hovering = $0 }
    }
}
