import SwiftUI

/// The window's ground: the playing song's cover, blurred into a wash of its colours across the
/// top, fading into the ground below. The sidebar's and the bar's glass pick it up. It reads the
/// song itself, so a new song redraws just this, not the window around it.
struct WindowWash: View {
    @Environment(Player.self) private var player

    var body: some View {
        Color.canvas
            .overlay(alignment: .top) {
                GeometryReader { geo in
                    let width = max(geo.size.width + 240, 240)
                    let base: CGFloat = 160
                    let scale = width / base
                    let artHeight = 620 / scale
                    let blurPad = 80 / scale
                    // Blurred small, flattened, then scaled up (as in NowPlayingView's LivingArtwork):
                    // avoids running a live 80 pt blur across the window behind every 120 Hz scroll frame.
                    ArtworkView(url: player.current?.artworkURL)
                        .frame(width: base, height: artHeight)
                        .padding(.bottom, blurPad)
                        .blur(radius: blurPad)
                        .saturation(1.3)
                        .drawingGroup()
                        .scaleEffect(scale, anchor: .topLeading)
                        .offset(x: -120, y: -220)
                        .opacity(0.45)
                        .id(player.current?.artworkURL)
                        .transition(.opacity)
                }
                .frame(height: 470)
                .clipped()
                .mask(LinearGradient(stops: [.init(color: .black, location: 0),
                                             .init(color: .clear, location: 0.92)],
                                     startPoint: .top, endPoint: .bottom))
                .animation(.easeInOut(duration: 0.8), value: player.current?.artworkURL)
            }
            .accessibilityHidden(true)
    }
}
