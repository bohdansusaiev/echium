import SwiftUI
import WebKit

/// Google sign-in, in a web view inside Fonola. Once the page lands on music.youtube.com signed in,
/// it hands back that site's cookies as one `Cookie` header. A page of `SignInSheet`.
struct SignInView: View {
    let onSignedIn: (String) -> Void
    let onBack: () -> Void
    @State private var signIn = SignIn()
    /// Why the page didn't load.
    @State private var problem: String?
    /// The page shown: whom a password typed into it goes to.
    @State private var page: URL?

    static let start = URL(string:
        "https://accounts.google.com/ServiceLogin?service=youtube&continue=https%3A%2F%2Fmusic.youtube.com%2F")!
    /// WebKit's own user agent has no "Version/… Safari/…", so Google and YouTube Music treat it as an
    /// unknown browser. Say it's Safari, which is the engine it is.
    static let userAgent =
        "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/605.1.15 (KHTML, like Gecko) "
        + "Version/26.0 Safari/605.1.15"

    var body: some View {
        VStack(spacing: 0) {
            Label(page?.host() ?? (problem == nil ? "Loading…" : "Not connected"),
                  systemImage: page?.scheme == "https" ? "lock.fill" : "lock.open")
                .font(.callout)
                .lineLimit(1)
                .truncationMode(.head)   // the end of an address says whose it is
                .padding(.top, 9)
            Text(Self.advice(for: page?.host()))
                .font(.caption)
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity)
                .padding(.top, 1)
                .padding(.bottom, 8)
            Divider()
            SignInWebView(start: Self.start, userAgent: Self.userAgent, onMake: { signIn.view = $0 },
                          onLoad: finishIfSignedIn, onShow: { (page, problem) = ($0, nil) },
                          onFail: { problem = $0 })
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            Divider()
            HStack {
                Text(problem ?? "Fonola doesn’t read or save your password.")
                    .font(.callout)
                    .foregroundStyle(.secondary)
                Spacer()
                Button("Back", action: goBack)
                    .keyboardShortcut(.cancelAction)
                    .buttonBorderShape(.capsule)
            }
            .padding(12)
        }
        .frame(height: 700)
        .onDisappear(perform: empty)   // closed some other way
    }

    /// Whose page it is, under its address: Google's own, or where it sends a school's or company's people.
    static func advice(for host: String?) -> String {
        let isGoogles = host.map { $0 == "google.com" || $0.hasSuffix(".google.com") } ?? false
        return isGoogles ? "This is Google’s page. Check the address before you type."
            : "Check the address before you type."
    }

    private func goBack() {
        empty()
        onBack()
    }

    private func empty() {
        guard let view = signIn.end() else { return }
        Task { await SignInWebView.empty(view) }
    }

    private func finishIfSignedIn(_ web: WKWebView) {
        Task {
            guard let cookies = await signIn.cookies(in: web) else { return }
            empty()
            onSignedIn(cookies)
        }
    }
}

/// One sign-in: it hands back a session once, and none after Cancel.
@MainActor final class SignIn {
    weak var view: WKWebView?
    private var isOver = false

    /// Cancelled, or done: the web view, for emptying, the first time.
    func end() -> WKWebView? {
        isOver = true
        defer { view = nil }
        return view
    }

    /// The session, as a `Cookie` header, once the page is YouTube Music's, signed in.
    func cookies(in web: WKWebView) async -> String? {
        guard !isOver, web.url?.scheme == "https", web.url?.host() == "music.youtube.com" else { return nil }
        let cookies = await web.configuration.websiteDataStore.httpCookieStore.allCookies()
            .filter { Self.applies($0.domain, to: "music.youtube.com") }
        // Landing there signed out also gets here; only a signed-in session has SAPISID. Or Cancel came meanwhile.
        guard !isOver, cookies.contains(where: { $0.name == "SAPISID" }) else { return nil }
        isOver = true
        return cookies.map { "\($0.name)=\($0.value)" }.joined(separator: "; ")
    }

    /// Whether a cookie set for `domain` (".youtube.com", "music.youtube.com") is sent to `host`.
    static func applies(_ domain: String, to host: String) -> Bool {
        let domain = domain.trimmingCharacters(in: CharacterSet(charactersIn: ".")).lowercased()
        return !domain.isEmpty && (host == domain || host.hasSuffix("." + domain))
    }
}
