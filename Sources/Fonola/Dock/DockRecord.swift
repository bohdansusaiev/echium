import SwiftUI
import WidgetShared

/// The app's icon with its record turning: the icon as the system draws it (Assets/AppIcon/dock-*.png), and over the
/// record a soft light going round. The arm stays still.
struct DockRecord: View {
    struct Art {
        let icon: NSImage
        let isDark: Bool
    }

    /// Where in the loop, 0 to 1.
    let moment: Double
    /// How much of the light shows, from 0, the icon as it is, to 1.
    let light: Double
    let art: Art
    let size: Double

    /// Half a turn: the light falls on two opposite sides, so the other half looks the same. Twenty-five frames a
    /// second: the light is so soft that no more are seen, and each one costs the Dock work.
    nonisolated static let loopTime = 1.6
    nonisolated static let frameCount = 40

    static func loop(_ art: Art, size: Double) -> [CGImage] {
        (0..<frameCount).compactMap { frame(Double($0) / Double(frameCount), light: 1, art: art, size: size) }
    }

    static func frame(_ moment: Double, light: Double, art: Art, size: Double) -> CGImage? {
        let renderer = ImageRenderer(content: DockRecord(moment: moment, light: light, art: art, size: size))
        renderer.scale = 2
        let side = Int(size * 2)
        // Eight bits a colour: the renderer's own picture has sixteen, twice the memory for nothing seen.
        guard let picture = renderer.cgImage,
              let context = CGContext(
                data: nil, width: side, height: side, bitsPerComponent: 8, bytesPerRow: 0,
                space: CGColorSpace(name: CGColorSpace.displayP3) ?? CGColorSpaceCreateDeviceRGB(),
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
        context.draw(picture, in: CGRect(x: 0, y: 0, width: side, height: side))
        return context.makeImage()
    }

    var body: some View {
        Canvas { context, _ in
            context.scaleBy(x: size / 1024, y: size / 1024)
            // The system's margin around an icon: the art fills 824 of the 1024 points.
            context.translateBy(x: 100, y: 100)
            context.scaleBy(x: 824.0 / 1024, y: 824.0 / 1024)
            context.drawLayer { layer in
                layer.addFilter(.shadow(color: .black.opacity(0.22), radius: 20, y: 12))
                layer.draw(Image(nsImage: art.icon), in: CGRect(x: 0, y: 0, width: 1024, height: 1024))
            }
            context.fill(Self.record, with: .conicGradient(
                Self.sheen(isDark: art.isDark, light: light), center: RecordPlayer.center,
                angle: .degrees(-55 + 180 * moment)))
        }
        .frame(width: size, height: size)
    }

    nonisolated private static let record = RecordPlayer.cutRecord()

    /// White on the dark icon's violet record, violet on the light one's white.
    nonisolated static func sheen(isDark: Bool, light: Double) -> Gradient {
        let color = isDark ? Color.white : Color(red: 98 / 255, green: 70 / 255, blue: 217 / 255)
        return Gradient(stops: stride(from: 0, through: 360, by: 4).map { angle in
            .init(color: color.opacity((isDark ? 0.62 : 0.5) * light * glow(at: angle)), location: angle / 360)
        })
    }

    /// Two soft beams, 76° wide and opposite each other.
    nonisolated static func glow(at angle: Double) -> Double {
        let off = abs(remainder(angle, 180))
        return off < 38 ? pow(cos(off / 76 * .pi), 2) : 0
    }
}
