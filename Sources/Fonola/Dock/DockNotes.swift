import SwiftUI

/// The app's icon with its three notes free to move: the icon's own glass, as the system draws it
/// (Assets/AppIcon/dock-*.png), cut out along each note and laid back over the icon's empty ground.
/// On the icon's 1024-point grid.
struct DockNotes: View {
    /// The icon without its notes, and with them.
    struct Art {
        let ground: NSImage
        let notes: NSImage
    }

    /// How far a note is from its place, in the grid's points (down is more), and how far it leans, in degrees.
    struct Shift: Equatable {
        var down = 0.0
        var lean = 0.0
    }

    let shifts: [Shift]
    let art: Art
    let size: Double

    nonisolated static let atRest = [Shift](repeating: Shift(), count: 3)

    /// A moment of the loop, 0 to 1: the notes float up and down, one after another. `strength` is how much of the way
    /// they go, from 0, at rest as in the icon, to 1.
    nonisolated static func shifts(at moment: Double, strength: Double = 1) -> [Shift] {
        (0..<3).map { note in
            let turn = (moment - Double(note) * 0.16) * 2 * .pi
            return Shift(down: -15.6 * strength * sin(turn), lean: 0.96 * strength * cos(turn))
        }
    }

    /// Twenty frames a second: the notes go so slowly that a frame moves them less than half a pixel, and each one
    /// costs the Dock work.
    nonisolated static let loopTime = 2.4
    nonisolated static let frameCount = 48

    static func loop(_ art: Art, size: Double) -> [CGImage] {
        (0..<frameCount).compactMap {
            frame(shifts(at: Double($0) / Double(frameCount)), art: art, size: size)
        }
    }

    static func frame(_ shifts: [Shift], art: Art, size: Double) -> CGImage? {
        let renderer = ImageRenderer(content: DockNotes(shifts: shifts, art: art, size: size))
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
            let icon = CGRect(x: 0, y: 0, width: 1024, height: 1024)
            context.drawLayer { layer in
                layer.addFilter(.shadow(color: .black.opacity(0.22), radius: 20, y: 12))
                layer.draw(Image(nsImage: art.ground), in: icon)
            }
            for (place, shift) in zip(Self.places, shifts) {
                context.drawLayer { layer in
                    layer.addFilter(.shadow(color: Color(red: 0.08, green: 0.03, blue: 0.27).opacity(0.28),
                                            radius: 11, y: 12))
                    layer.concatenate(Self.move(place, by: shift))
                    layer.clip(to: Self.outline(of: place))
                    layer.draw(Image(nsImage: art.notes), in: icon)
                }
            }
        }
        .frame(width: size, height: size)
    }

    /// Where a note's head is in the icon, and how far the note leans there.
    struct Place {
        let head: CGPoint
        let lean: Double
    }

    nonisolated static let places = [
        Place(head: CGPoint(x: 213, y: 517), lean: -2), Place(head: CGPoint(x: 372, y: 803), lean: 2),
        Place(head: CGPoint(x: 713, y: 638), lean: -3)
    ]

    /// Up or down, and leaning about its head.
    nonisolated static func move(_ place: Place, by shift: Shift) -> CGAffineTransform {
        CGAffineTransform(translationX: place.head.x, y: place.head.y + shift.down)
            .rotated(by: shift.lean * .pi / 180).translatedBy(x: -place.head.x, y: -place.head.y)
    }

    /// The note in its place, as AppIcon.icon/Assets/notes.svg has it.
    nonisolated static func outline(of place: Place) -> Path {
        let head = Path(ellipseIn: CGRect(x: -114, y: -95, width: 228, height: 190))
            .applying(CGAffineTransform(rotationAngle: -28 * .pi / 180))
        var stem = Path()
        stem.move(to: CGPoint(x: 32.1, y: -15.1))
        stem.addLine(to: CGPoint(x: 32.1, y: -386))
        stem.addArc(center: CGPoint(x: 71.1, y: -386), radius: 39, startAngle: .degrees(180), endAngle: .zero,
                    clockwise: false)
        stem.addCurve(to: CGPoint(x: 228.1, y: -196), control1: CGPoint(x: 120.1, y: -314),
                      control2: CGPoint(x: 226.1, y: -318))
        stem.addCurve(to: CGPoint(x: 198.1, y: -100), control1: CGPoint(x: 228.6, y: -160),
                      control2: CGPoint(x: 218.1, y: -128))
        stem.addQuadCurve(to: CGPoint(x: 171.1, y: -112), control: CGPoint(x: 173, y: -86))
        stem.addCurve(to: CGPoint(x: 110.1, y: -240), control1: CGPoint(x: 176.1, y: -172),
                      control2: CGPoint(x: 154.1, y: -222))
        stem.addLine(to: CGPoint(x: 110.1, y: -15.1))
        stem.closeSubpath()
        return head.union(stem).applying(
            CGAffineTransform(translationX: place.head.x, y: place.head.y).rotated(by: place.lean * .pi / 180)
                .scaledBy(x: 0.903, y: 0.903))
    }
}
