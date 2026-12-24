import SwiftUI

/// The app's icon drawn here, so that its bars can move: Assets/AppIcon/AppIcon.icon's own shapes and colours, on its
/// 1024-point grid, without the glass that only the system draws.
struct DockBars: View {
    /// Each bar's share of its full height: left, middle, right.
    let levels: [Double]
    let ground: NSImage
    let isDark: Bool
    let size: Double

    /// The bars as the icon has them.
    nonisolated static let still = zip([440.0, 700, 540], fullHeights).map { $0 / $1 }

    /// The bars at a moment of their loop, 0 to 1, which ends where it starts: a wave that runs from left to right.
    /// Never as short as they are wide, which would leave a ball.
    nonisolated static func levels(at moment: Double) -> [Double] {
        [0, 0.16, 0.32].map { 0.8 - 0.2 * cos((moment - $0) * 2 * .pi) }
    }

    /// Thirty frames a second: at twenty the bars weren't as smooth, and each frame costs the Dock work.
    static let loopTime = 1.6
    static let frameCount = 48

    static func loop(on ground: NSImage, isDark: Bool, size: Double) -> [ImageRenderer<DockBars>] {
        (0..<frameCount).map { frame in
            let levels = levels(at: Double(frame) / Double(frameCount))
            let renderer = ImageRenderer(content: DockBars(levels: levels, ground: ground, isDark: isDark, size: size))
            renderer.scale = 2
            return renderer
        }
    }

    var body: some View {
        Canvas { context, _ in
            context.scaleBy(x: size / 1024, y: size / 1024)
            // The system's margin around an icon: the art fills 824 of the 1024 points.
            context.translateBy(x: 100, y: 100)
            context.scaleBy(x: 824.0 / 1024, y: 824.0 / 1024)
            context.drawLayer { layer in
                layer.addFilter(.shadow(color: .black.opacity(0.22), radius: 20, y: 12))
                layer.draw(Image(nsImage: ground), in: CGRect(x: 0, y: 0, width: 1024, height: 1024))
            }
            drawBars(in: context)
        }
        .frame(width: size, height: size)
    }

    private func color(_ hex: Int) -> Color {
        Color(red: Double(hex >> 16) / 255, green: Double(hex >> 8 & 255) / 255, blue: Double(hex & 255) / 255)
    }

    nonisolated private static let fullHeights = [560.0, 760, 640]

    /// The middle one last: it's in front, and the others show through it.
    private func drawBars(in context: GraphicsContext) {
        let middle = isDark ? [color(0x9a82ff), color(0x6a4fda)] : [color(0x8a6ff5), color(0x5a3fcb)]
        let bars = [
            (index: 0, x: 322.0, colors: [color(0xb9a8ff), color(0x8f78f6)]),
            (index: 2, x: 702.0, colors: [color(0xa18bfb), color(0x7257ea)]),
            (index: 1, x: 512.0, colors: middle)
        ]
        for bar in bars {
            let height = Self.fullHeights[bar.index] * levels[bar.index]
            let rect = CGRect(x: bar.x - 130, y: 512 - height / 2, width: 260, height: height)
            let fill = GraphicsContext.Shading.linearGradient(
                Gradient(colors: bar.colors), startPoint: CGPoint(x: 0, y: rect.minY),
                endPoint: CGPoint(x: 0, y: rect.maxY))
            context.drawLayer { layer in
                layer.opacity = isDark ? 0.96 : 0.88
                layer.addFilter(.shadow(color: .black.opacity(0.18), radius: 14, y: 10))
                layer.fill(Path(roundedRect: rect, cornerRadius: 130), with: fill)
            }
            // The light along a glass edge.
            let edge = Path(roundedRect: rect.insetBy(dx: 4, dy: 4), cornerRadius: 126)
            context.stroke(edge, with: .color(.white.opacity(0.28)), lineWidth: 8)
        }
    }
}
