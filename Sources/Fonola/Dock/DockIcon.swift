import AppKit
import SwiftUI

/// The Dock icon while a song plays, as picked in Settings › Appearance (`PlayingIcon`): nothing changes, or
/// its notes move. Nothing moves with Reduce Motion or Low Power Mode on, or while the display sleeps.
/// The notes ease in, and back to rest when paused, where the app's own icon takes over.
@MainActor
enum DockIcon {
    private static var isShowing = false

    /// Watches the player for as long as the app runs. Unbundled (`swift run`) there's no icon to change.
    static func watch(_ player: Player) {
        guard PlayingIcon.art(isDark: false) != nil else { return }
        Task {
            await observeChanges { player.isPlaying } _: { isPlaying in
                if isPlaying, !isShowing {
                    isShowing = true
                    Task { await show(while: player) }
                }
            }
        }
    }

    private static func showOwnIcon() {
        guard NSApp.dockTile.contentView != nil else { return }
        NSApp.dockTile.contentView = nil
        NSApp.dockTile.display()
    }

    /// Moves the notes until the player has paused and they're back at rest. While they may not move, it looks once a
    /// second for a new pick, or for leave to. The Dock only shows pictures it's handed, so every frame costs it work:
    /// see `DockNotes.frameCount`.
    private static func show(while player: Player) async {
        defer { isShowing = false }
        let tile = NSImageView()
        tile.imageScaling = .scaleProportionallyUpOrDown
        let frameTime = Duration.seconds(DockNotes.loopTime / Double(DockNotes.frameCount))
        let start = ContinuousClock.now
        var loop: Loop?
        var strength = 0.0
        while player.isPlaying || strength > 0 {
            let moves = player.isPlaying && mayMove && PlayingIcon.chosen() == .moving
            strength = eased(strength, towards: moves ? 1 : 0)
            guard strength > 0 else {
                loop = nil   // its frames are 12 MB
                showOwnIcon()
                if player.isPlaying { try? await Task.sleep(for: .seconds(1)) }
                continue
            }
            let isDark = PlayingIcon.isDark()
            if loop?.isDark != isDark { loop = Loop(isDark: isDark) }
            // By the clock, so a late frame is skipped and the notes keep their pace.
            let frame = Int((ContinuousClock.now - start) / frameTime)
            if let next = loop?.picture(frame, strength: strength) {
                NSApp.dockTile.contentView = tile
                tile.image = next
                NSApp.dockTile.display()
            }
            try? await Task.sleep(until: start + frameTime * (frame + 1), tolerance: .zero)
        }
    }

    /// One frame nearer: a third of a second all the way.
    nonisolated static func eased(_ strength: Double, towards goal: Double) -> Double {
        let step = 1.0 / 7
        return abs(goal - strength) <= step * 1.001 ? goal : strength + (goal > strength ? step : -step)
    }

    private static var mayMove: Bool {
        !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
            && !ProcessInfo.processInfo.isLowPowerModeEnabled && CGDisplayIsAsleep(CGMainDisplayID()) == 0
    }

    /// The frames for one look of the Dock, drawn once. Easing in and out, they're drawn as they're needed.
    private struct Loop {
        let isDark: Bool
        private let art: DockNotes.Art
        private let frames: [NSImage]
        private static let size = 128.0

        @MainActor
        init?(isDark: Bool) {
            guard let art = PlayingIcon.art(isDark: isDark) else { return nil }
            self.isDark = isDark
            self.art = art
            frames = DockNotes.loop(art, size: Self.size).map(Self.image)
            guard !frames.isEmpty else { return nil }
        }

        @MainActor
        func picture(_ frame: Int, strength: Double) -> NSImage? {
            let index = frame % frames.count
            guard strength < 1 else { return frames[index] }
            // Slow to leave and slow to land.
            let part = strength * strength * (3 - 2 * strength)
            let shifts = DockNotes.shifts(at: Double(index) / Double(frames.count), strength: part)
            return DockNotes.frame(shifts, art: art, size: Self.size).map(Self.image)
        }

        private static func image(_ picture: CGImage) -> NSImage {
            NSImage(cgImage: picture, size: NSSize(width: size, height: size))
        }
    }
}
