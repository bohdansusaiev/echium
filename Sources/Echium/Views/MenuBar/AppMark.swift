import AppKit

/// The app icon's three bars as a template image for the menu bar (it takes the bar's colour, light or dark). Apart
/// from each other: this small, and in one colour, bars that overlap would be one blot.
@MainActor
enum AppMark {
    /// The mark, its last bar a play triangle while a song plays, and a dot at its top right for an update the user
    /// hasn't looked at. Both are drawn into the image because the status item shows only the label's image, never a
    /// SwiftUI overlay. Always the same size, so nothing beside it shifts.
    static func image(isPlaying: Bool, badged: Bool) -> NSImage {
        let image = NSImage(size: NSSize(width: 18, height: 18), flipped: true) { _ in
            NSColor.black.set()
            // Whole points at 18, so that their edges are sharp.
            for (x, height) in [(1.0, 8.0), (7, 14), (13, 10)].prefix(isPlaying ? 2 : 3) {
                let bar = NSRect(x: x, y: 9 - height / 2, width: 4, height: height)
                NSBezierPath(roundedRect: bar, xRadius: 2, yRadius: 2).fill()
            }
            if isPlaying {
                let triangle = NSBezierPath()
                triangle.move(to: NSPoint(x: 13, y: 6))
                triangle.line(to: NSPoint(x: 17.2, y: 9))
                triangle.line(to: NSPoint(x: 13, y: 12))
                triangle.close()
                triangle.lineWidth = 1   // rounds its corners
                triangle.lineJoinStyle = .round
                triangle.fill()
                triangle.stroke()
            }
            if badged {
                // A ring knocked out of the mark around the dot, so it reads as a badge.
                let dot = NSRect(x: 13, y: 0, width: 5, height: 5)
                NSGraphicsContext.current?.compositingOperation = .destinationOut
                NSBezierPath(ovalIn: dot.insetBy(dx: -1.5, dy: -1.5)).fill()
                NSGraphicsContext.current?.compositingOperation = .sourceOver
                NSColor.black.setFill()
                NSBezierPath(ovalIn: dot).fill()
            }
            return true
        }
        image.isTemplate = true
        image.accessibilityDescription = "Echium" + (isPlaying ? ", playing" : "")
            + (badged ? ", update available" : "")
        return image
    }
}
