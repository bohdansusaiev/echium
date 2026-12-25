import SwiftUI

/// What a bar's line and its color share: where a drag on the line would land, and where the line is.
@MainActor @Observable final class BarScrub {
    nonisolated static let space = "playerBar"
    /// In seconds; nil while no drag is on.
    var dragTo: Double?
    /// The line's left and right end in the bar.
    var line: ClosedRange<CGFloat> = 0...0

    /// How far the song is, 0 to 1: as heard, or as dragged. A live stream has no end, so it's full.
    func fraction(of player: Player) -> Double {
        if player.isLive { return 1 }
        return player.duration > 0 ? min(1, max(0, (dragTo ?? player.position) / player.duration)) : 0
    }
}

/// The floating bar's progress line, between the time played and the song's length: a click or a drag along it seeks,
/// where it's let go.
struct BarTimeline: View {
    let scrub: BarScrub

    var body: some View {
        HStack(spacing: 8) {
            TimePlayed(at: scrub.dragTo)
            ScrubLine(scrub: scrub)
            SongLength()
        }
        .font(.subheadline.monospacedDigit())
        .foregroundStyle(QuietOnGlass())
        .padding(.horizontal, 4)
    }
}

/// The line itself, thicker under the pointer and with a playhead, for a bar whose color fills with it (`BarFill`): the
/// floating one, the toolbar's and the sidebar card's.
struct ScrubLine: View {
    let scrub: BarScrub
    @Environment(Player.self) private var player
    @State private var hovering = false

    var body: some View {
        Line(scrub: scrub, isThick: hovering || scrub.dragTo != nil)
            .overlay {   // a drag on it never moves the window instead
                if !player.isLive { ScrubberMouse(onChange: drag, onEnd: release) }
            }
            .onHover { hovering = $0 }
            .playbackPositionAccessibility(player)
            .onGeometryChange(for: ClosedRange<CGFloat>.self) { geometry in
                let frame = geometry.frame(in: .named(BarScrub.space))
                return frame.minX...max(frame.minX, frame.maxX)
            } action: { scrub.line = $0 }
    }

    private func drag(to fraction: Double) { scrub.dragTo = player.duration * fraction }

    private func release(at fraction: Double) {
        if player.duration > 0 { player.seek(to: player.duration * fraction) }
        scrub.dragTo = nil
    }

    private struct Line: View {
        let scrub: BarScrub
        let isThick: Bool
        @Environment(Player.self) private var player

        var body: some View {
            let fraction = scrub.fraction(of: player)
            Rectangle()
                .fill(QuietOnGlass().opacity(0.24))
                .overlay(alignment: .leading) {
                    Rectangle().fill(QuietOnGlass()).scaleEffect(x: fraction, anchor: .leading)
                }
                .frame(height: isThick ? 6 : 4)
                .clipShape(.capsule)
                .overlay(alignment: .leading) {
                    if isThick, !player.isLive {
                        Circle().fill(.primary).frame(width: 10, height: 10)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .visualEffect { content, proxy in
                                content.offset(x: (proxy.size.width - 10) * fraction)
                            }
                    }
                }
                .animation(.easeOut(duration: 0.12), value: isThick)
                .frame(maxHeight: .infinity)
        }
    }
}
