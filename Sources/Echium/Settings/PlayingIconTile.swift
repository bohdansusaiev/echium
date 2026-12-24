import SwiftUI

/// The Dock icon this choice shows while a song plays. The moving bars move here as they do in the Dock.
struct PlayingIconTile: View {
    let icon: PlayingIcon
    let isSelected: Bool
    let action: () -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private let isDark = PlayingIcon.isDark()
    private let size = CGSize(width: 56, height: 56)

    var body: some View {
        SettingsTile(title: icon.title, isSelected: isSelected, size: size, action: action) {
            Image(nsImage: PlayingIcon.picture(isDark: isDark, size: size.width) ?? NSApp.applicationIconImage)
                .resizable()
                // Over the picture, not in place of it: the form would line the row up by the AppKit view's baseline.
                .overlay {
                    if icon == .movingBars, !reduceMotion, !ProcessInfo.processInfo.isLowPowerModeEnabled,
                       let ground = PlayingIcon.ground(isDark: isDark) {
                        MovingBars(ground: ground, isDark: isDark, size: size.width)
                    }
                }
        }
    }
}
