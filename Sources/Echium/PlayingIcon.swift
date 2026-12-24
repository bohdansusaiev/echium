import AppKit
import SwiftUI

/// What the Dock icon becomes while a song plays: Settings › Appearance.
enum PlayingIcon: String, CaseIterable, Identifiable {
    // Saved by these names. `playBadge` was one too, until 0.1.1: whoever had it gets the still ones.
    case stillBars, movingBars

    static let key = "playingIcon"
    static func chosen(in defaults: UserDefaults = .standard) -> PlayingIcon {
        defaults.string(forKey: key).flatMap(PlayingIcon.init) ?? .stillBars
    }

    var id: Self { self }
    var title: LocalizedStringResource {
        switch self {
        case .movingBars: "Moving bars"
        case .stillBars: "No change"
        }
    }

    /// The icon as it is.
    @MainActor
    static func picture(isDark: Bool, size: Double) -> NSImage? {
        guard let ground = ground(isDark: isDark) else { return nil }
        let icon = DockBars(levels: DockBars.still, ground: ground, isDark: isDark, size: size)
        let renderer = ImageRenderer(content: icon)
        renderer.scale = 2
        return renderer.nsImage
    }

    /// The icon without its bars. From the app bundle, where package.sh puts it: nil unbundled (`swift run`).
    static func ground(isDark: Bool) -> NSImage? {
        Bundle.main.image(forResource: isDark ? "DockIcon-dark" : "DockIcon-light")
    }

    /// Whether the Dock shows dark icons: System Settings › Appearance › Icon & widget style, which macOS 15 hasn't
    /// got. There's no API for it. Clear and tinted ones move as the light or dark icon.
    static func isDark(in defaults: UserDefaults = .standard) -> Bool {
        let style = defaults.string(forKey: "AppleIconAppearanceTheme") ?? ""
        return style.hasSuffix("Dark")
            || style.hasSuffix("Automatic") && defaults.string(forKey: "AppleInterfaceStyle") == "Dark"
    }
}
