import SwiftUI

struct GeneralPane: View {
    @State private var loginItem = LoginItem()
    @AppStorage(LaunchPage.key) private var openOn = LaunchPage.home
    @AppStorage(MenuBarItem.key) private var showsMenuBarExtra = false
    @AppStorage("menuBarTitle") private var showsMenuBarTitle = false
    @AppStorage(SongNotifications.key) private var notifiesSongChanges = false
    /// The song on the Discord profile (Rich Presence): `DiscordPresence` follows the same default.
    @AppStorage("discordPresence") private var showsPresence = false
    @Environment(UpdateChecker.self) private var updates
    /// Why notifications are off when the toggle was turned on: shown in its caption.
    @State private var notificationProblem: String?

    var body: some View {
        Form {
            Section("Startup") {
                Toggle(isOn: $loginItem.isOn) {
                    Text("Open Echium when you log in")
                    Text(loginItem.caption)
                }
                Picker(selection: $openOn) {
                    Text("Home").tag(LaunchPage.home)
                    Text("The last page I used").tag(LaunchPage.lastPage)
                } label: {
                    Text("First page")
                    Text("What you see when Echium opens.")
                }
                .tint(.primary)
            }
            Section("Menu bar and notifications") {
                Toggle(isOn: $showsMenuBarExtra) {
                    Text("Show Echium in the menu bar")
                    Text("Adds an icon at the top of your screen. Click it for the controls and Up Next.")
                }
                Toggle(isOn: $showsMenuBarTitle) {
                    Text("Show the song title in the menu bar")
                    Text("The song’s name appears next to the icon.")
                }
                .disabled(!showsMenuBarExtra)
                Toggle(isOn: $notifiesSongChanges) {
                    Text("Notify me when the song changes")
                    Text(notificationProblem ?? "Shows the new song while you use another app.")
                }
                .task(id: notifiesSongChanges) { await confirmNotifications() }
                if DiscordPresence.applicationID != nil {
                    Toggle("Show the song on Discord", isOn: $showsPresence)
                }
            }
            if updates.currentVersion != nil { UpdatesSettingsSection() }
        }
        .formStyle(.grouped)
        .onAppear(perform: loginItem.refresh)
    }

    /// Turned on (or found on): macOS must allow it. Refused, the toggle goes back off and says why.
    private func confirmNotifications() async {
        guard notifiesSongChanges else { return }
        notificationProblem = await SongNotifications.requestPermission()
        if notificationProblem != nil { notifiesSongChanges = false }
    }
}
