import Cocoa
import WebKit
import dueNorthCore

/// A small browser window on the library's login page. Once you are signed in it
/// reads the session out of the saved cookies and hands it back.
final class SignInWindowController: NSWindowController, WKNavigationDelegate {

    static let loginURL = URL(string: "https://more.bibliocommons.com/user/login?destination=%2Fv2%2Fholds")!

    private let webView: WKWebView
    private let onSession: (Session) -> Void
    private var finished = false
    private var checking = false

    init(onSession: @escaping (Session) -> Void) {
        self.onSession = onSession
        let frame = NSRect(x: 0, y: 0, width: 520, height: 680)
        webView = WKWebView(frame: frame, configuration: WKWebViewConfiguration())

        let window = NSWindow(contentRect: frame,
                              styleMask: [.titled, .closable, .resizable, .miniaturizable],
                              backing: .buffered, defer: false)
        window.title = "Sign in to the library"
        window.isReleasedWhenClosed = false
        window.contentView = webView
        window.center()

        super.init(window: window)
        webView.navigationDelegate = self
    }

    required init?(coder: NSCoder) { fatalError("not used") }

    func show() {
        NSApp.activate(ignoringOtherApps: true)
        showWindow(nil)
        window?.makeKeyAndOrderFront(nil)
        if webView.url == nil {
            webView.load(URLRequest(url: SignInWindowController.loginURL))
        }
    }

    // MARK: WKNavigationDelegate

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        guard !finished, let url = webView.url else { return }

        if url.path.hasPrefix("/user/login") {
            logFormFields()
            return
        }

        guard let host = url.host, host.hasSuffix("bibliocommons.com"), !checking else { return }
        checking = true
        window?.title = "Checking your sign-in..."

        SessionGrabber.grab { [weak self] result in
            DispatchQueue.main.async {
                guard let strongSelf = self else { return }
                strongSelf.checking = false
                switch result {
                case .success(let session):
                    strongSelf.finished = true
                    strongSelf.window?.close()
                    strongSelf.onSession(session)
                case .failure(let error):
                    let text = (error as? ClientError)?.message ?? error.localizedDescription
                    strongSelf.window?.title = "Couldn't read the sign-in: " + text
                }
            }
        }
    }

    func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
        window?.title = "Couldn't load the page: " + error.localizedDescription
    }

    func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
        window?.title = "Couldn't load the page: " + error.localizedDescription
    }

    // MARK: diagnostics

    /// Prints the login form's field names (never what you type) to the Xcode console,
    /// so Keychain autofill can be wired up properly later.
    private func logFormFields() {
        let js = "Array.prototype.map.call(document.querySelectorAll('input,button'), function(e){return [e.tagName, e.type, e.name, e.id, e.placeholder].join(':');}).join(' | ');"
        webView.evaluateJavaScript(js) { result, _ in
            NSLog("dueNorth login form: %@", (result as? String) ?? "(none)")
        }
    }
}
