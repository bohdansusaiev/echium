import SwiftUI

/// The playing song's cover where the player shows it (the toolbar, the floating bar or the
/// sidebar card): Now Playing's big cover flies out of it and back. Gone while Now Playing shows,
/// so there's one cover to fly.
struct FlyingCover: View {
    let cover: Namespace.ID
    let cornerRadius: CGFloat
    @Environment(Player.self) private var player
    @Environment(\.showsNowPlaying) private var showsNowPlaying
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        if showsNowPlaying?.wrappedValue != true {
            Color.clear
                .overlay { ArtworkView(url: player.current?.artworkURL) }
                .clipShape(.rect(cornerRadius: cornerRadius))
                .matchedGeometryEffect(id: "cover", in: cover, properties: reduceMotion ? [] : .frame)
                // Solid all the way, under Now Playing's own, which fades with the rest of it: fading as well, the
                // cover was see-through for most of its flight.
                .transition(reduceMotion ? .opacity : .modifier(active: Solid(by: 0), identity: Solid(by: 1)))
        }
    }

    /// Looks the same at both ends, so that the cover stays for the whole flight.
    private struct Solid: ViewModifier {
        let by: Double
        func body(content: Content) -> some View { content.opacity(0.999 + 0.001 * by) }
    }
}
