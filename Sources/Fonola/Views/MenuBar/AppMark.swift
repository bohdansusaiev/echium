import AppKit
import WidgetShared

/// The app icon's record as a template image for the menu bar (it takes the bar's colour, light or dark).
@MainActor
enum AppMark {
    /// The steps the arm takes between off the record, 0, and on it: a quarter of a second at 30 a second.
    nonisolated static let steps = 8

    /// The mark, its arm on the record while a song plays and off it when none does, and a dot for an update the user
    /// hasn't looked at. Both are drawn into the image because the status item shows only the label's image, never a
    /// SwiftUI overlay. Always the same size, so nothing beside it shifts.
    static func image(isPlaying: Bool, step: Int? = nil, badged: Bool) -> NSImage {
        let way = Double(step ?? (isPlaying ? steps : 0)) / Double(steps)
        let mark = RecordPlayer.mark(degrees: RecordPlayer.armOff * (1 - way * way * (3 - 2 * way))).cgPath
        let image = NSImage(size: NSSize(width: 18, height: 18), flipped: true) { _ in
            guard let context = NSGraphicsContext.current else { return false }
            NSColor.black.set()
            context.cgContext.addPath(mark)
            context.cgContext.fillPath()
            // At the top left, the one corner that's clear of the record and of the arm wherever it is.
            if badged { NSBezierPath(ovalIn: NSRect(x: 0, y: 0, width: 3.5, height: 3.5)).fill() }
            return true
        }
        image.isTemplate = true
        image.accessibilityDescription = "Fonola" + (isPlaying ? ", playing" : "")
            + (badged ? ", update available" : "")
        return image
    }
}
