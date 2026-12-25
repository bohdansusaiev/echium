import AppKit

/// The app icon's note over a hill as a template image for the menu bar (it takes the bar's colour, light or dark).
/// One hill, apart from the note: this small, and in one colour, three would be one blot.
@MainActor
enum AppMark {
    /// The mark, a play triangle beside the note while a song plays, and a dot at its top right for an update the user
    /// hasn't looked at. Both are drawn into the image because the status item shows only the label's image, never a
    /// SwiftUI overlay. Always the same size, so nothing beside it shifts.
    static func image(isPlaying: Bool, badged: Bool) -> NSImage {
        let image = NSImage(size: NSSize(width: 18, height: 18), flipped: true) { _ in
            NSColor.black.set()
            // The stem on whole points at 18, so that its edges are sharp.
            NSBezierPath(roundedRect: NSRect(x: 9, y: 0, width: 2, height: 10), xRadius: 1, yRadius: 1).fill()
            let head = NSBezierPath(ovalIn: NSRect(x: -3.6, y: -2.7, width: 7.2, height: 5.4))
            head.transform(using: AffineTransform(rotationByDegrees: -20))
            head.transform(using: AffineTransform(translationByX: 7.5, byY: 9.6))
            head.fill()
            let hill = NSBezierPath()
            hill.move(to: NSPoint(x: 1.5, y: 16.5))
            hill.curve(
                to: NSPoint(x: 16.5, y: 16.5), controlPoint1: NSPoint(x: 6, y: 14),
                controlPoint2: NSPoint(x: 12, y: 14))
            hill.lineWidth = 1.5
            hill.lineCapStyle = .round
            hill.stroke()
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
