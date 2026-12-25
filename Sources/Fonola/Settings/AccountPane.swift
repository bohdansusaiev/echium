import SwiftUI

struct AccountPane: View {
    @Environment(Account.self) private var account
    @AppStorage("reportHistory") private var reportsHistory = true
    @AppStorage("restrictedMode") private var restrictedMode = false
    @State private var signingIn = false

    var body: some View {
        Form {
            if account.accounts.isEmpty {
                Section {
                    LabeledContent {
                        Button("Sign In…", action: signIn)
                    } label: {
                        Text("Not signed in")
                        Text("Sign in with Google to see your playlists, likes and mixes.")
                    }
                }
            } else {
                Section {
                    ForEach(account.accounts) { AccountRow(saved: $0) }
                    HStack {
                        Spacer()
                        Button("Add Account…", action: signIn)
                    }
                } header: {
                    Text("Accounts")
                } footer: {
                    Text("Click your name at the bottom of the sidebar to switch between them. "
                         + "Each account’s session stays in "
                         + "your Keychain, on this Mac only. Downloads and settings are shared.")
                }
            }
            Section("YouTube") {
                Toggle(isOn: $reportsHistory) {
                    Text("Save what I play to my YouTube history")
                    Text("YouTube uses it for Listen again and your recommendations.")
                }
                Toggle(isOn: $restrictedMode) {
                    Text("Restricted Mode")
                    Text("Hides songs with explicit words everywhere in Fonola.")
                }
                .task(id: restrictedMode) { await account.setRestrictedMode(restrictedMode) }
            }
        }
        .formStyle(.grouped)
        .sheet(isPresented: $signingIn) { SignInSheet() }
    }

    /// As the main window's Sign In and Add Account… do.
    private func signIn() {
        signingIn = true
    }
}
