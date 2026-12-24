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
                    Text("The account picture in the toolbar switches between them. Each account’s session stays in "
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
                    Text("Hides songs with explicit words everywhere in Echium.")
                }
                .task(id: restrictedMode) { await account.setRestrictedMode(restrictedMode) }
            }
        }
        .formStyle(.grouped)
        .sheet(isPresented: $signingIn) { SignInView(onSignedIn: finishSignIn) }
    }

    /// As the toolbar's Sign In and Add Account… do: Google's page in a sheet, then the session it hands back.
    private func signIn() {
        signingIn = true
    }

    private func finishSignIn(cookies: String) {
        Task { await account.signIn(cookies: cookies) }
    }
}
