import Foundation
import Testing
import WebKit
@testable import Fonola

/// The sign-in window: what it hands back, where its pages may go, and what it says when one doesn't load.
@MainActor struct SignInTests {
    /// Cancel, clicked as the session was being read, signed the person in all the same.
    @Test func cancelledMeansNotSignedIn() async throws {
        let web = try await signedInPage(), signIn = SignIn()
        signIn.view = web
        let reading = Task { await signIn.cookies(in: web) }
        await Task.yield()
        #expect(signIn.end() === web)
        #expect(await reading.value == nil)
    }

    @Test func aSessionIsHandedBackOnceWithYouTubesCookiesAlone() async throws {
        let web = try await signedInPage(), signIn = SignIn()
        #expect(await signIn.cookies(in: web) == "SAPISID=secret")
        #expect(await signIn.cookies(in: web) == nil)
    }

    /// Only Google's own pages are said to be Google's: a school's or company's sign-in isn't, nor a look-alike.
    @Test func onlyGooglesPageIsCalledGoogles() {
        #expect(SignInView.advice(for: "accounts.google.com").contains("Google’s page"))
        for host in ["login.example.edu", "accounts.google.com.example.org", "notgoogle.com", nil] {
            #expect(!SignInView.advice(for: host).contains("Google’s page"))
        }
    }

    /// WebKit gives an address that isn't a web page to whichever app it belongs to.
    @Test func aPageOpensNoOtherApp() async throws {
        let asked = Asked(), configuration = WKWebViewConfiguration()
        configuration.websiteDataStore = .nonPersistent()
        configuration.setURLSchemeHandler(asked, forURLScheme: "fonola-test")
        let web = WKWebView(frame: .zero, configuration: configuration)
        var said: [String] = []
        let loads = SignInWebView.Loads(onLoad: { _ in }, onShow: { _ in }, onFail: { said.append($0) })
        web.navigationDelegate = loads
        try await show("<iframe></iframe>", at: "https://a.test/", in: web)
        for script in ["location.href = 'fonola-test://page'; 0",
                       "document.querySelector('iframe').src = 'fonola-test://frame'; 0"] {
            _ = try await web.evaluateJavaScript(script)
            try await Task.sleep(for: .milliseconds(300))
        }
        #expect(asked.addresses.isEmpty)
        #expect(said.isEmpty, "the page is still there to use")
        withExtendedLifetime(loads) {}
    }

    /// Offline, the window stayed empty, "Loading…" over it, and never said why.
    @Test(arguments: ["https://127.0.0.1:47999/", "https://127.0.0.1:1/"])   // nobody answers; a port WebKit won't ask
    func aPageThatDoesntLoadSaysSo(_ address: String) async throws {
        // WebKit before macOS 27 shows an empty page for a port it won't ask, and says nothing of it.
        if #unavailable(macOS 27), address.hasSuffix(":1/") { return }
        let configuration = WKWebViewConfiguration()
        configuration.websiteDataStore = .nonPersistent()
        let web = WKWebView(frame: .zero, configuration: configuration)
        var said: [String] = []
        let loads = SignInWebView.Loads(onLoad: { _ in }, onShow: { _ in }, onFail: { said.append($0) })
        web.navigationDelegate = loads
        web.load(URLRequest(url: URL(string: address)!))
        // Up to half a minute: WebKit is slow to start on CI's Macs.
        for _ in 0..<1200 where said.isEmpty { try await Task.sleep(for: .milliseconds(25)) }
        #expect(said.count == 1)
        #expect(said.first?.contains("didn’t load") == true)
        withExtendedLifetime(loads) {}
    }

    private func signedInPage() async throws -> WKWebView {
        let configuration = WKWebViewConfiguration()
        configuration.websiteDataStore = .nonPersistent()
        let web = WKWebView(frame: .zero, configuration: configuration)
        for (name, domain) in [("SAPISID", ".youtube.com"), ("SID", ".google.com"), ("other", "notyoutube.com")] {
            let cookie = try #require(HTTPCookie(properties: [.name: name, .value: "secret", .domain: domain, .path: "/"]))
            await configuration.websiteDataStore.httpCookieStore.setCookie(cookie)
        }
        try await show("<h1>Music</h1>", at: "https://music.youtube.com/", in: web)
        return web
    }

    /// Made here: nothing is asked of the site it says it's from.
    private func show(_ page: String, at address: String, in web: WKWebView) async throws {
        web.loadHTMLString(page, baseURL: URL(string: address))
        for _ in 0..<200 where web.isLoading { try await Task.sleep(for: .milliseconds(25)) }
        #expect(web.url?.absoluteString == address)
    }

    private final class Asked: NSObject, WKURLSchemeHandler {
        var addresses: [URL?] = []
        func webView(_ web: WKWebView, start task: any WKURLSchemeTask) { addresses.append(task.request.url) }
        func webView(_ web: WKWebView, stop task: any WKURLSchemeTask) {}
    }
}
