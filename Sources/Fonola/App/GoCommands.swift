import SwiftUI

/// The main window's way through the pages it has shown: the Go menu, the Back button and a swipe all go by it.
struct PageTravel {
    let canGoBack: Bool
    let canGoForward: Bool
    let goBack: () -> Void
    let goForward: () -> Void
}

extension FocusedValues {
    @Entry var travel: PageTravel?
}

/// The Go menu: Back and Forward, also where the window has no button for them.
struct GoCommands: Commands {
    @FocusedValue(\.travel) private var travel

    var body: some Commands {
        CommandMenu("Go") {
            Button("Back") { travel?.goBack() }
                .keyboardShortcut("[")
                .disabled(travel?.canGoBack != true)
            Button("Forward") { travel?.goForward() }
                .keyboardShortcut("]")
                .disabled(travel?.canGoForward != true)
        }
    }
}
