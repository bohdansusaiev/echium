import AppKit
import SwiftUI
import YTMKit

/// The Settings scene: toolbar tabs, each a grouped Form of stock controls.
struct SettingsView: View {
    /// Older versions had four more, and saved which was open by these names: one of theirs opens the standard pane.
    enum Pane: String { case general, appearance, playback, account }

    @AppStorage("settingsTab") private var tab = Pane.general
    @FocusState private var paneHasFocus: Bool

    var body: some View {
        TabView(selection: $tab) {
            Tab("General", systemImage: "gearshape", value: .general) { GeneralPane() }
            Tab("Appearance", systemImage: "circle.lefthalf.filled", value: .appearance) { AppearancePane() }
            Tab("Playback", systemImage: "play.circle", value: .playback) { PlaybackPane() }
            Tab("Account", systemImage: "person.crop.circle", value: .account) { AccountPane() }
        }
        // Tall enough for General not to scroll, and for Appearance down to Sidebar (the title bar and tabs add 88).
        .frame(width: 620, height: 600)
        // The window's first focus, and again on each pane: with keyboard navigation on, the first
        // control (Appearance's Toolbar tile) took it, and its ring read as a second selection.
        // Tab still moves through the controls, ring and all.
        .focusable()
        .focusEffectDisabled()
        .focused($paneHasFocus)
        .onChange(of: tab, initial: true) { paneHasFocus = true }
    }
}
