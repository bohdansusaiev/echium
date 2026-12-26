import AppKit

/// One of the app icon's notes as a template image for the menu bar (it takes the bar's colour, light or dark).
/// One: this small, three would be specks.
@MainActor
enum AppMark {
    /// The mark, a play triangle beside the note while a song plays, and a dot at its top right for an update the user
    /// hasn't looked at. Both are drawn into the image because the status item shows only the label's image, never a
    /// SwiftUI overlay. Always the same size, so nothing beside it shifts.
    static func image(isPlaying: Bool, badged: Bool) -> NSImage {
        let image = NSImage(size: NSSize(width: 18, height: 18), flipped: true) { _ in
            NSColor.black.set()
            // The stem on whole points at 18, so that its edges are sharp.
            let note = NSBezierPath()
            note.move(to: NSPoint(x: 7, y: 13.5))
            note.line(to: NSPoint(x: 7, y: 2))
            note.curve(
                to: NSPoint(x: 9, y: 2), controlPoint1: NSPoint(x: 7, y: 0.7), controlPoint2: NSPoint(x: 9, y: 0.7))
            note.curve(
                to: NSPoint(x: 12.4, y: 9.6), controlPoint1: NSPoint(x: 9.3, y: 4.2),
                controlPoint2: NSPoint(x: 14.6, y: 5))
            note.curve(
                to: NSPoint(x: 9, y: 6.6), controlPoint1: NSPoint(x: 12.2, y: 7.6),
                controlPoint2: NSPoint(x: 10.8, y: 7))
            note.line(to: NSPoint(x: 9, y: 13.5))
            note.close()
            note.fill()
            let head = NSBezierPath(ovalIn: NSRect(x: -3.7, y: -2.9, width: 7.4, height: 5.8))
            head.transform(using: AffineTransform(rotationByDegrees: -26))
            head.transform(using: AffineTransform(translationByX: 5.5, byY: 13.7))
            head.fill()
            if isPlaying {
                let triangle = NSBezierPath()
                triangle.move(to: NSPoint(x: 13, y: 11))
                triangle.line(to: NSPoint(x: 17.2, y: 14))
                triangle.line(to: NSPoint(x: 13, y: 17))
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
        image.accessibilityDescription = "Fonola" + (isPlaying ? ", playing" : "")
            + (badged ? ", update available" : "")
        return image
    }
}
