import SwiftUI

/// Whether Fonola is in the menu bar: only once turned on in Settings › General.
enum MenuBarItem {
    /// Not the "menuBarExtra" it was up to 0.1.4: SwiftUI saved that as on for everyone, asked for or not.
    static let key = "menuBarItem"
}

/// The menu bar item itself: the app's mark (its arm on the record while a song plays, and a dot for an update not yet
/// seen), and, if Settings › General says so, the song's title, cut short so it doesn't crowd the bar.
struct MenuBarLabel: View {
    let player: Player
    let updates: UpdateChecker
    @AppStorage("menuBarTitle") private var showsTitle = false
    @State private var step: Int?

    var body: some View {
        Image(nsImage: AppMark.image(isPlaying: player.isPlaying, step: step, badged: updates.isUnseen))
            .task(id: player.isPlaying) { await moveArm(playing: player.isPlaying) }
        if showsTitle, let title = player.current?.title {
            Text(title.count > 24 ? title.prefix(23) + "…" : title)
        }
    }

    /// Lays the arm on the record or lifts it off, picture by picture: the status item shows no SwiftUI animation.
    private func moveArm(playing: Bool) async {
        let end = playing ? AppMark.steps : 0
        while let now = step, now != end, !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion {
            try? await Task.sleep(for: .milliseconds(33))
            guard !Task.isCancelled else { return }
            step = now + (end > now ? 1 : -1)
        }
        step = end
    }
}
