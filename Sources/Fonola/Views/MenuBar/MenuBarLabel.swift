import SwiftUI

/// Whether Fonola is in the menu bar: only once turned on in Settings › General.
enum MenuBarItem {
    /// Not the "menuBarExtra" it was up to 0.1.4: SwiftUI saved that as on for everyone, asked for or not.
    static let key = "menuBarItem"
}

/// The menu bar item itself: the app's mark (with a play triangle while a song plays, and a dot for an update not yet
/// seen), and, if Settings › General says so, the song's title, cut short so it doesn't crowd the bar.
struct MenuBarLabel: View {
    let player: Player
    let updates: UpdateChecker
    @AppStorage("menuBarTitle") private var showsTitle = false

    var body: some View {
        Image(nsImage: AppMark.image(isPlaying: player.isPlaying, badged: updates.isUnseen))
        if showsTitle, let title = player.current?.title {
            Text(title.count > 24 ? title.prefix(23) + "…" : title)
        }
    }
}
