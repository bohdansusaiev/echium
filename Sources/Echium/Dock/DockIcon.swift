import AppKit
import SwiftUI

/// The Dock icon while a song plays, as picked in Settings › Appearance (`PlayingIcon`): nothing changes, or
/// its bars move. Nothing moves with Reduce Motion or Low Power Mode on, or while the display sleeps.
/// The app's own icon is back when paused.
@MainActor
enum DockIcon {
    /// Watches the player for as long as the app runs. Unbundled (`swift run`) there's no icon to change.
    static func watch(_ player: Player) {
        guard PlayingIcon.ground(isDark: false) != nil else { return }
        Task {
            var bars: Task<Void, Never>?
            await observeChanges { player.isPlaying } _: { isPlaying in
                bars?.cancel()
                bars = nil
                if isPlaying {
                    bars = Task { await show() }
                } else {
                    showOwnIcon()
                }
            }
        }
    }

    private static func showOwnIcon() {
        guard NSApp.dockTile.contentView != nil else { return }
        NSApp.dockTile.contentView = nil
        NSApp.dockTile.display()
    }

    /// Shows the picked icon until it's cancelled. Still, it looks once a second for a new pick, or bars that may move
    /// again. The Dock only shows pictures it's handed, so every frame costs it work: see `DockBars.frameCount`.
    private static func show() async {
        guard !Task.isCancelled else { return }   // paused again before it began
        let tile = NSImageView()
        tile.imageScaling = .scaleProportionallyUpOrDown
        let frameTime = Duration.seconds(DockBars.loopTime / Double(DockBars.frameCount))
        let start = ContinuousClock.now
        var shown: Look?
        var frames: [NSImage] = []
        while !Task.isCancelled {
            let isDark = PlayingIcon.isDark()
            let picked = mayMove ? PlayingIcon.chosen() : .stillBars
            let look = Look(icon: picked, isDark: isDark)
            if look != shown {
                shown = look
                frames = self.frames(of: look)
            }
            guard !frames.isEmpty else {
                showOwnIcon()
                try? await Task.sleep(for: .seconds(1))
                continue
            }
            // By the clock, so a late frame is skipped and the bars keep their pace.
            let frame = Int((ContinuousClock.now - start) / frameTime)
            let next = frames[frame % frames.count]
            if NSApp.dockTile.contentView !== tile || tile.image !== next {
                NSApp.dockTile.contentView = tile
                tile.image = next
                NSApp.dockTile.display()
            }
            if frames.count > 1 {
                try? await Task.sleep(until: start + frameTime * (frame + 1), tolerance: .zero)
            } else {
                try? await Task.sleep(for: .seconds(1))
            }
        }
    }

    private static var mayMove: Bool {
        !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
            && !ProcessInfo.processInfo.isLowPowerModeEnabled && CGDisplayIsAsleep(CGMainDisplayID()) == 0
    }

    private struct Look: Equatable {
        let icon: PlayingIcon
        let isDark: Bool
    }

    private static func frames(of look: Look) -> [NSImage] {
        switch look.icon {
        case .stillBars: []
        case .movingBars:
            PlayingIcon.ground(isDark: look.isDark).map {
                DockBars.loop(on: $0, isDark: look.isDark, size: 128).compactMap(\.nsImage)
            } ?? []
        }
    }
}
