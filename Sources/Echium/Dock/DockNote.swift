import SwiftUI

/// The app's icon drawn here, so that its note can move over the hills: Assets/AppIcon/AppIcon.icon's own shapes and
/// colours, on its 1024-point grid, without the glass that only the system draws.
struct DockNote: View {
    /// How far each part is from its place in the icon, in the grid's points: down is more.
    struct Pose: Equatable {
        var note = 0.0
        /// The back hill, the middle one and the front one.
        var hills = [0.0, 0, 0]
    }

    let pose: Pose
    let ground: NSImage
    let isDark: Bool
    let size: Double

    /// A moment of the loop, 0 to 1, which ends where it starts, as the icon is: the note rises and lands, and the
    /// hills go by under it, one after another.
    nonisolated static func pose(at moment: Double) -> Pose {
        let turn = moment * 2 * .pi
        return Pose(
            note: -30 * (1 - cos(turn)),
            hills: [(16.0, 1.6), (14, 0.8), (10, 0)].map { reach, late in reach * (sin(turn - late) + sin(late)) })
    }

    /// Thirty frames a second: at twenty it wasn't as smooth, and each frame costs the Dock work.
    static let loopTime = 1.6
    static let frameCount = 48

    static func loop(on ground: NSImage, isDark: Bool, size: Double) -> [ImageRenderer<DockNote>] {
        (0..<frameCount).map { frame in
            let pose = pose(at: Double(frame) / Double(frameCount))
            let renderer = ImageRenderer(content: DockNote(pose: pose, ground: ground, isDark: isDark, size: size))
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
            let icon = CGRect(x: 0, y: 0, width: 1024, height: 1024)
            context.drawLayer { layer in
                layer.addFilter(.shadow(color: .black.opacity(0.22), radius: 20, y: 12))
                layer.draw(Image(nsImage: ground), in: icon)
            }
            context.clip(to: Path(roundedRect: icon.insetBy(dx: 2, dy: 2), cornerRadius: 230, style: .continuous))
            drawHill(Self.hills[0], movedBy: pose.hills[0], in: context)
            drawHill(Self.hills[1], movedBy: pose.hills[1], in: context)
            drawNote(in: context)
            drawHill(Self.hills[2], movedBy: pose.hills[2], in: context)
        }
        .frame(width: size, height: size)
    }

    private struct Hill {
        /// Where its line is, how far that bends (up in the middle, or down), and how wide the bend is.
        let line: Double, bend: Double, width: Double
        let light: Double, dark: Double
        let darkColors: [Int]
    }

    nonisolated private static let hills = [
        Hill(line: 668, bend: -46, width: 240, light: 0.22, dark: 0.55, darkColors: [0x2c2842, 0x1f1c2e]),
        Hill(line: 742, bend: 54, width: 215, light: 0.4, dark: 0.7, darkColors: [0x35304f, 0x242037]),
        Hill(line: 868, bend: -34, width: 260, light: 0.62, dark: 0.9, darkColors: [0x3b3560, 0x262144])
    ]

    private func shading(_ hexes: [Int], from top: Double, to bottom: Double) -> GraphicsContext.Shading {
        let colors = hexes.map {
            Color(red: Double($0 >> 16) / 255, green: Double($0 >> 8 & 255) / 255, blue: Double($0 & 255) / 255)
        }
        return .linearGradient(
            Gradient(colors: colors), startPoint: CGPoint(x: 0, y: top), endPoint: CGPoint(x: 0, y: bottom))
    }

    private func drawHill(_ hill: Hill, movedBy move: Double, in context: GraphicsContext) {
        var edge = Path()
        edge.addLines(stride(from: -16.0, through: 1040, by: 16).map {
            CGPoint(x: $0, y: hill.line + move - hill.bend * cos(($0 - 512) / hill.width))
        })
        var shape = edge
        shape.addLine(to: CGPoint(x: 1040, y: 1100))
        shape.addLine(to: CGPoint(x: -16, y: 1100))
        shape.closeSubpath()
        var glass = context
        glass.opacity = isDark ? hill.dark : hill.light
        glass.fill(shape, with: shading(isDark ? hill.darkColors : [0xffffff, 0xefeaff], from: hill.line, to: 1024))
        // The light along a glass edge.
        context.stroke(edge, with: .color(.white.opacity(isDark ? 0.14 : 0.45)), lineWidth: 5)
    }

    private func drawNote(in context: GraphicsContext) {
        var shape = Path(ellipseIn: CGRect(x: -114.4, y: -88.2, width: 228.8, height: 176.4))
            .applying(CGAffineTransform(translationX: 509.4, y: 686.6).rotated(by: -20 * .pi / 180))
        shape.addRoundedRect(
            in: CGRect(x: 563.6, y: 248, width: 58.5, height: 456), cornerSize: CGSize(width: 29.2, height: 29.2))
        var note = context
        note.translateBy(x: 0, y: pose.note)
        note.addFilter(.shadow(color: .black.opacity(0.18), radius: 14, y: 10))
        note.fill(shape, with: shading(isDark ? [0xb9a6ff, 0x8f74fb] : [0xffffff, 0xefeaff], from: 248, to: 775))
    }
}
