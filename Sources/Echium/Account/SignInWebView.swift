import SwiftUI
import WebKit

/// Sign-in's web view, which calls `onLoad` each time a page finishes loading. Its cookie store is
/// non-persistent: Echium keeps the only copy of the session, so cookie rotation never leaves a stale
/// twin behind for Google to flag as stolen.
struct SignInWebView: NSViewRepresentable {
    let start: URL
    let userAgent: String
    /// The web view, made.
    let onMake: (WKWebView) -> Void
    let onLoad: (WKWebView) -> Void
    /// A page has begun to show: its address, to show whose it is.
    let onShow: (URL?) -> Void
    /// A page didn't load: what to tell the person.
    let onFail: (String) -> Void

    func makeNSView(context: Context) -> WKWebView {
        let configuration = WKWebViewConfiguration()
        configuration.websiteDataStore = .nonPersistent()
        configuration.writingToolsBehavior = .none   // for a password, no; and it kept the page long after
        let web = WKWebView(frame: .zero, configuration: configuration)
        web.customUserAgent = userAgent
        web.navigationDelegate = context.coordinator
        web.load(URLRequest(url: start))
        onMake(web)
        return web
    }

    func updateNSView(_ web: WKWebView, context: Context) {
        context.coordinator.onLoad = onLoad
        context.coordinator.onShow = onShow
        context.coordinator.onFail = onFail
    }

    /// Leaves the page and forgets all it had, for as the sheet closes. macOS can hold on to a web view (Writing Tools
    /// did), and its pages with it: Google's and YouTube Music's stayed, 250 MB each, until Echium quit.
    static func empty(_ web: WKWebView) async {
        web.navigationDelegate = nil
        web.stopLoading()
        web.load(URLRequest(url: URL(string: "about:blank")!))
        for _ in 0..<40 where web.isLoading || web.url?.scheme != "about" {
            try? await Task.sleep(for: .milliseconds(50))
        }
        // The pages gone back from too, which only this lets go of.
        await web.configuration.websiteDataStore.removeData(ofTypes: WKWebsiteDataStore.allWebsiteDataTypes(),
                                                            modifiedSince: .distantPast)
    }

    func makeCoordinator() -> Loads { Loads(onLoad: onLoad, onShow: onShow, onFail: onFail) }

    final class Loads: NSObject, WKNavigationDelegate {
        var onLoad: (WKWebView) -> Void
        var onShow: (URL?) -> Void
        var onFail: (String) -> Void

        init(onLoad: @escaping (WKWebView) -> Void, onShow: @escaping (URL?) -> Void,
             onFail: @escaping (String) -> Void) {
            self.onLoad = onLoad
            self.onShow = onShow
            self.onFail = onFail
        }

        func webView(_ web: WKWebView, didCommit navigation: WKNavigation!) { onShow(web.url) }

        func webView(_ web: WKWebView, didFinish navigation: WKNavigation!) { onLoad(web) }

        /// Encrypted pages only, wherever a school's or company's own sign-in leads. Left to itself, WebKit hands any
        /// other address (`mailto:`, an app's own) to the app it belongs to, without a word.
        func webView(_ web: WKWebView, decidePolicyFor action: WKNavigationAction) async -> WKNavigationActionPolicy {
            ["https", "about", "blob", "data"].contains(action.request.url?.scheme?.lowercased()) ? .allow : .cancel
        }

        func webView(_ web: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!,
                     withError error: any Error) {
            failed(error)
        }

        func webView(_ web: WKWebView, didFail navigation: WKNavigation!, withError error: any Error) { failed(error) }

        func webViewWebContentProcessDidTerminate(_ web: WKWebView) {
            onFail("The page stopped working. Click Cancel, then sign in again.")
        }

        private func failed(_ error: any Error) {
            // Not a page that gave way to the next one, or that `decidePolicyFor` turned down (WebKit's 102).
            let code = (error as? URLError)?.code, webKit = error as NSError
            guard code != .cancelled, !(webKit.domain == "WebKitErrorDomain" && webKit.code == 102) else { return }
            onFail(code == .notConnectedToInternet
                ? "You’re not connected to the internet. Connect, click Cancel, then sign in again."
                : "The page didn’t load. Check your connection, click Cancel, then sign in again.")
        }
    }
}
