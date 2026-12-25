import SwiftUI

/// The first time Fonola opens: it plays at once, and an account can come later.
struct SignInWelcome: View {
    let signIn: () -> Void
    let close: () -> Void

    var body: some View {
        SignInPage(title: "Welcome to Fonola", detail: "Play something right away. No account needed.",
                   showsIcon: true) {
            SignInFact(icon: "music.note", title: "Without an account",
                       text: "Search, play, albums, artists and lyrics.")
            SignInFact(icon: "person", title: "With your Google account",
                       text: "Your playlists, likes and history too. You can add it any time.")
        } buttons: {
            SignInSecondButton(title: "Sign In with Google…", action: signIn)
            Button("Start Listening", action: close).keyboardShortcut(.defaultAction).buttonStyle(.prominent)
        }
    }
}

/// Before Google's page: who sees the password, where the session stays, and why there's no Touch ID.
struct SignInPromise: View {
    let next: () -> Void
    let connections: () -> Void
    let close: () -> Void

    var body: some View {
        SignInPage(title: "Bring in your music", detail: "Google’s own sign-in page opens next.") {
            SignInFact(icon: "lock", title: "Your password is for Google alone",
                       text: "Fonola never reads it and never saves it.")
            SignInFact(icon: "laptopcomputer", title: "Your session stays on this Mac",
                       text: """
                           It is kept in the macOS Keychain and sent only to Google and YouTube. Sign \
                           out, and Fonola deletes it.
                           """)
            SignInFact(icon: "touchid", title: "Touch ID isn’t available on this page",
                       text: """
                           Apple allows it only in approved web browsers. If Google asks for a passkey, \
                           choose **Try another way**.
                           """)
            VStack(alignment: .leading, spacing: 5) {
                Text("Our promise").fontWeight(.semibold)
                Group {
                    Text("""
                        Fonola is made for listening, not for collecting. We never receive any \
                        information about you. There are no Fonola servers, no analytics and no \
                        advertising.
                        """)
                    Text("""
                        You don’t have to take our word for it: the source code is public, and anyone \
                        can examine it.
                        """)
                }
                .foregroundStyle(QuietOnGlass())
                .fixedSize(horizontal: false, vertical: true)
                HStack(spacing: 18) {
                    Link("Read the Source Code", destination: SignInPage<EmptyView, EmptyView>.source)
                    Button("What Fonola Connects To", action: connections).buttonStyle(.plain)
                }
                .foregroundStyle(.tint)
                .pointingHand()
                .padding(.top, 3)
            }
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(.fill.tertiary, in: .rect(cornerRadius: 14))
        } buttons: {
            SignInSecondButton(title: "Not Now", action: close).keyboardShortcut(.cancelAction)
            Button("Continue to Google", action: next).keyboardShortcut(.defaultAction).buttonStyle(.prominent)
        }
    }
}

/// Everything Fonola connects to. A new address in the app belongs here too.
struct SignInConnections: View {
    let back: () -> Void

    var body: some View {
        SignInPage(title: "What Fonola connects to", detail: "The complete list. None of it comes to us.") {
            SignInFact(icon: "globe", title: "Google and YouTube",
                       text: """
                           Your sign-in, search, music and pictures. With an account, YouTube also keeps \
                           your listening history, as it does on its website.
                           """)
            SignInFact(icon: "text.quote", title: "LRCLib",
                       text: """
                           Finds lyrics. It receives the song’s title, artist, album and length, and \
                           nothing about your account.
                           """)
            SignInFact(icon: "arrow.down.circle", title: "GitHub",
                       text: "Looks for and downloads new versions of Fonola.")
            SignInFact(icon: "bubble.left", title: "Discord, only if you turn it on",
                       text: "Shows the song you’re playing on your profile. It is off by default.")
        } buttons: {
            Link("Read the Source Code", destination: SignInPage<EmptyView, EmptyView>.source)
                .foregroundStyle(.tint)
                .pointingHand()
            Button("Back", action: back).keyboardShortcut(.cancelAction).buttonStyle(.prominent)
        }
    }
}

/// Signed in, the library on its way to the sidebar.
struct SignInDone: View {
    let close: () -> Void
    @Environment(Account.self) private var account

    var body: some View {
        SignInPage(title: "You’re signed in",
                   detail: account.info == nil || account.isLoadingLibrary
                       ? "Your playlists and likes are on their way to the sidebar."
                       : "Your playlists and likes are in the sidebar.",
                   showsIcon: true) {
            Text("To remove the account from this Mac later, open **Settings › Account** and choose **Sign Out**.")
                .fixedSize(horizontal: false, vertical: true)
                .padding(14)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(.fill.tertiary, in: .rect(cornerRadius: 14))
        } buttons: {
            Button("Start Listening", action: close).keyboardShortcut(.defaultAction).buttonStyle(.prominent)
        }
    }
}

/// Google ended the session: nothing to worry about, and nothing is lost.
struct SignInAgain: View {
    let next: () -> Void
    let close: () -> Void
    @Environment(Account.self) private var account

    var body: some View {
        SignInPage(title: "Please sign in again", detail: detail, showsIcon: true) {
            SignInFact(icon: "music.note", title: "Your music can go on",
                       text: "Choose Not Now to search and play as usual.")
            SignInFact(icon: "laptopcomputer", title: "Nothing on this Mac is lost",
                       text: """
                           Your queue and downloads are still here. Your playlists, likes and recently \
                           played songs return when you sign in.
                           """)
        } buttons: {
            SignInSecondButton(title: "Not Now", action: close).keyboardShortcut(.cancelAction)
            Button("Sign In…", action: next).keyboardShortcut(.defaultAction).buttonStyle(.prominent)
        }
    }

    private var detail: LocalizedStringKey {
        account.endedName.isEmpty
            ? """
                Google has ended your session on this Mac. This happens from time to time, for example \
                after a password change.
                """
            : """
                Google has ended \(account.endedName)’s session on this Mac. This happens from time to \
                time, for example after a password change.
                """
    }
}

// MARK: Parts

/// A page of the sheet: its title, what it says, and its buttons at the bottom right, the main one last.
struct SignInPage<Content: View, Buttons: View>: View {
    let title: LocalizedStringKey
    let detail: LocalizedStringKey
    var showsIcon = false
    @ViewBuilder let content: Content
    @ViewBuilder let buttons: Buttons

    static var source: URL { URL(string: "https://github.com/bohdansusaiev/fonola")! }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            VStack(spacing: 4) {
                if showsIcon {
                    Image(nsImage: NSApp.applicationIconImage)
                        .resizable()
                        .frame(width: 76, height: 76)
                        .padding(.bottom, 4)
                        .accessibilityHidden(true)
                }
                Text(title).font(.title.bold()).accessibilityAddTraits(.isHeader)
                Text(detail)
                    .foregroundStyle(QuietOnGlass())
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity)
            content
            HStack(spacing: 8) {
                Spacer()
                buttons
            }
            .buttonBorderShape(.capsule)
            .controlSize(.large)
            .padding(.top, 4)
        }
        .foregroundStyle(TextOnGlass())
        .padding(22)
    }
}

/// One thing to know, with its icon.
struct SignInFact: View {
    let icon: String
    let title: LocalizedStringKey
    let text: LocalizedStringKey

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: icon)
                .font(.system(size: 18))
                .foregroundStyle(.tint)
                .frame(width: 26)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 1) {
                Text(title).fontWeight(.semibold)
                Text(text).foregroundStyle(QuietOnGlass()).fixedSize(horizontal: false, vertical: true)
            }
        }
        .accessibilityElement(children: .combine)
    }
}

/// The button beside the main one: clear glass, or macOS's own grey where there's none.
struct SignInSecondButton: View {
    let title: LocalizedStringKey
    let action: () -> Void
    @AppStorage("liquidGlass") private var liquidGlass = true
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    var body: some View {
        let button = Button(action: action) { Text(title).foregroundStyle(TextOnGlass()) }
            .tint(nil as Color?)
            .pointingHand()
        if #available(macOS 26, *), liquidGlass, !reduceTransparency {
            button.buttonStyle(.glass)
        } else {
            button.buttonStyle(.bordered)
        }
    }
}

/// Smaller words on glass: the system's grey is too faint there, whatever is behind.
struct QuietOnGlass: ShapeStyle {
    func resolve(in environment: EnvironmentValues) -> some ShapeStyle {
        environment.colorScheme == .dark ? Color.white.opacity(0.75) : Color.black.opacity(0.72)
    }
}
