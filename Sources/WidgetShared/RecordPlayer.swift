import SwiftUI

/// The app icon's drawing, a record and its arm, on the icon's 1024-point grid (Assets/AppIcon/AppIcon.icon has the
/// same), and the small one drawn from it for the menu bar and the widgets.
public enum RecordPlayer {
    public static let center = CGPoint(x: 512, y: 512)
    /// How far across the record is, and the hole in its middle.
    public static let record = 712.0, hole = 248.0

    /// The top of the arm, which it turns about.
    private static let pivot = CGPoint(x: 916, y: 146)
    private static let needle = CGPoint(x: 756, y: 672)

    /// The arm with its needle head, `wider` than the icon's own by so much on each side.
    public static func arm(wider: Double = 0, degrees: Double = 0) -> Path {
        let line = armLine.strokedPath(StrokeStyle(lineWidth: 65 + 2 * wider, lineCap: .round))
        // Its back stays in the arm, however wide.
        let side = CGRect(x: -70, y: -56.5 - wider, width: 143.5 + wider, height: 113 + 2 * wider)
        let head = Path(roundedRect: side, cornerRadius: 28.5 + wider, style: .circular).applying(
            CGAffineTransform(translationX: needle.x, y: needle.y).rotated(by: atan2(126, -150)))
        return line.union(head).applying(turn(degrees))
    }

    /// The icon's record without its hole, cut away 40 points around the arm.
    public static func cutRecord() -> Path {
        circle(record, about: center).subtracting(circle(hole, about: center)).subtracting(cut(gap: 40))
    }

    /// What the arm takes out of the record: itself, a gap around it, and everything on its far side.
    private static func cut(gap: Double) -> Path {
        var far = armLine
        far.addLine(to: CGPoint(x: 1000, y: 832))
        far.addLine(to: CGPoint(x: 1380, y: -44))
        far.closeSubpath()
        return arm(wider: gap).union(far)
    }

    private static var armLine: Path {
        var line = Path()
        line.move(to: pivot)
        line.addCurve(to: needle, control1: CGPoint(x: 930, y: 426), control2: CGPoint(x: 906, y: 546))
        return line
    }

    private static func turn(_ degrees: Double) -> CGAffineTransform {
        CGAffineTransform(translationX: pivot.x, y: pivot.y).rotated(by: degrees * .pi / 180)
            .translatedBy(x: -pivot.x, y: -pivot.y)
    }

    private static func circle(_ width: Double, about center: CGPoint) -> Path {
        Path(ellipseIn: CGRect(x: center.x - width / 2, y: center.y - width / 2, width: width, height: width))
    }

    /// How far the small one's arm swings out to be off the record.
    public static let armOff = -22.0

    /// The small one, 18 points square. Its circles are on whole points around one centre: off them, a record this
    /// small comes out lopsided. `degrees` is the arm's turn, from 0, on the record, to `armOff`.
    public static func mark(degrees: Double = 0) -> Path {
        let middle = CGPoint(x: 7, y: 10)
        let scale = 14 / record
        let small = CGAffineTransform(translationX: middle.x, y: middle.y).scaledBy(x: scale, y: scale)
            .translatedBy(x: -center.x, y: -center.y)
        var mark = circle(14, about: middle).subtracting(circle(5, about: middle))
        if degrees > armOff { mark = mark.subtracting(cut(gap: 48).applying(turn(degrees)).applying(small)) }
        return mark.union(circle(2, about: middle)).union(arm(wider: 3.5, degrees: degrees).applying(small))
    }
}
