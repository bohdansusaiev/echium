import SwiftUI

/// macOS's text styles, each a point bigger: a window looked at from further away than a document. Named as
/// SwiftUI's own, which these stand in for all over the app.
extension Font {
    static let largeTitle = Font.system(size: 28)
    static let title = Font.system(size: 23)
    static let title2 = Font.system(size: 18)
    static let title3 = Font.system(size: 16)
    static let headline = Font.system(size: 14, weight: .bold)
    static let body = Font.system(size: 14)
    static let callout = Font.system(size: 13)
    static let subheadline = Font.system(size: 12)
    static let footnote = Font.system(size: 11)
    static let caption = Font.system(size: 11)
    static let caption2 = Font.system(size: 11)
}
