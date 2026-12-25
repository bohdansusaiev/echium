import SwiftUI

/// The color that fills a player as the song goes on: the cover's two main colors, toned so that the words over them
/// always read. Its soft front is where the line's playhead is, and as the song ends it's at the bar's own end.
/// Only a picture: the line is what VoiceOver reads and what seeks.
struct BarFill: View {
    let scrub: BarScrub
    @Environment(Player.self) private var player
    @Environment(\.colorScheme) private var scheme
    @Environment(\.colorSchemeContrast) private var contrast
    /// The last cover's stay until the next one's are known.
    @State private var colors: [ArtworkRGB] = []

    /// Half of the front's soft edge.
    nonisolated static let softness: CGFloat = 30

    /// Where the middle of the front is: over the playhead, and in the song's last part ahead of it, as the line ends
    /// before the bar does. At the end the bar is full, soft edge and all.
    nonisolated static func front(at fraction: Double, line: ClosedRange<CGFloat>, width: CGFloat) -> CGFloat {
        let playhead = line.lowerBound + (line.upperBound - line.lowerBound) * fraction
        return playhead + max(0, width + softness - line.upperBound) * pow(fraction, 8)
    }

    var body: some View {
        GeometryReader { geometry in
            let width = max(1, geometry.size.width)
            let end = Self.front(at: scrub.fraction(of: player), line: scrub.line, width: width) + Self.softness
            let shades = colors.map { $0.toned(for: scheme).color }
            let first = shades.first ?? .gray, second = shades.last ?? .gray
            Rectangle().fill(LinearGradient(
                stops: [.init(color: first, location: 0),
                        .init(color: second, location: max(0, 1 - 2 * Self.softness / max(end, 1))),
                        .init(color: second.opacity(0), location: 1)],
                startPoint: .leading, endPoint: UnitPoint(x: end / width, y: 0.5)))
        }
        .opacity(player.current == nil ? 0 : contrast == .increased ? 0.1 : ArtworkRGB.fillOpacity)
        .animation(.easeOut(duration: 0.4), value: colors)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
        .task(id: player.current?.artworkURL) {
            guard let url = player.current?.artworkURL else { return colors = [] }
            let found = await Covers.image(for: url).map { image in
                Task.detached(priority: .utility) { ArtworkColor.main(in: image) }
            }
            let main = await found?.value ?? []
            if !Task.isCancelled { colors = main }
        }
    }
}

extension ArtworkRGB {
    /// How much of the color shows over the bar's glass.
    static let fillOpacity = 0.18

    /// Not so dark under black words, nor so bright under white ones, that they'd be hard to read; its hue stays.
    func toned(for scheme: ColorScheme) -> ArtworkRGB {
        scheme == .light ? limited(toward: 1) { $0.relativeLuminance >= 0.3 }
            : limited(toward: 0) { $0.relativeLuminance <= 0.25 }
    }
}
