import Cocoa
import WebKit
import dueNorthCore

final class SignInWindowController: NSWindowController, WKNavigationDelegate {
    static let loginURL = URL(string: "https://more.bibliocommons.com/user/login?destination=%2Fv2%2Fholds")!
    private let webView: WKWebView
    private let onSession: (Session) -> Void
    private var finished = false
    private var checking = false
    private var pending: (String, String)?
    private let nameField = NSTextField()
    private let pinField = NSSecureTextField()
    private let keepBox = NSButton(checkboxWithTitle: "Keep me signed in", target: nil, action: nil)
    private let status = NSTextField(labelWithString: "")

    init(onSession: @escaping (Session) -> Void) {
        self.onSession = onSession
        webView = WKWebView(frame: NSRect(x: 0, y: 0, width: 520, height: 10), configuration: WKWebViewConfiguration())
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 360, height: 240),
                              styleMask: [.titled, .closable], backing: .buffered, defer: false)
        window.title = "Sign in to the library"
        window.isReleasedWhenClosed = false
        super.init(window: window)
        webView.navigationDelegate = self
        buildForm(in: window)
        if let (a, p) = KeychainStore.load() {
            nameField.stringValue = a; pinField.stringValue = p; keepBox.state = .on
            pending = (a, p)
            status.stringValue = "Signing in…"
            webView.load(URLRequest(url: SignInWindowController.loginURL))
        }
    }
    required init?(coder: NSCoder) { fatalError("not used") }

    private func buildForm(in window: NSWindow) {
        let view = NSView(frame: NSRect(x: 0, y: 0, width: 360, height: 240))
        func label(_ t: String, _ y: CGFloat) -> NSTextField {
            let l = NSTextField(labelWithString: t); l.frame = NSRect(x: 30, y: y, width: 300, height: 18); return l
        }
        nameField.frame = NSRect(x: 30, y: 158, width: 300, height: 24)
        nameField.placeholderString = "Library card / username"
        pinField.frame = NSRect(x: 30, y: 108, width: 300, height: 24)
        pinField.placeholderString = "PIN"
        keepBox.frame = NSRect(x: 30, y: 76, width: 200, height: 20)
        keepBox.state = .on
        let button = NSButton(title: "Sign In", target: self, action: #selector(signIn))
        button.frame = NSRect(x: 230, y: 30, width: 100, height: 28)
        button.keyEquivalent = "\r"
        status.frame = NSRect(x: 30, y: 34, width: 190, height: 18)
        [label("Library card / username", 186), nameField, label("PIN", 136), pinField, keepBox, status, button].forEach { view.addSubview($0) }
        webView.frame = NSRect(x: 0, y: 0, width: 360, height: 1)
        view.addSubview(webView)
        window.contentView = view
        window.center()
    }

    @objc private func signIn() {
        let a = nameField.stringValue, p = pinField.stringValue
        guard !a.isEmpty, !p.isEmpty else { status.stringValue = "Enter card and PIN"; return }
        if keepBox.state == .on { KeychainStore.save(account: a, password: p) }
        pending = (a, p)
        status.stringValue = "Signing in…"
        webView.load(URLRequest(url: SignInWindowController.loginURL))
    }

    func show() {
        NSApp.activate(ignoringOtherApps: true)
        showWindow(nil); window?.makeKeyAndOrderFront(nil)
    }

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        guard !finished, let url = webView.url else { return }
        if url.path.hasPrefix("/user/login") {
            guard let (a, p) = pending else { return }
            let attempt = pending; pending = nil
            DispatchQueue.main.asyncAfter(deadline: .now() + 1) { [weak self] in self?.fill(a: attempt!.0, p: attempt!.1, tries: 10) }
            return
        }
        checkSession(url: url)
    }

    private func fill(a: String, p: String, tries: Int) {
            func esc(_ s: String) -> String { return s.replacingOccurrences(of: "\\", with: "\\\\").replacingOccurrences(of: "'", with: "\\'") }
            let js = "function setV(e,v){var d=Object.getOwnPropertyDescriptor(window.HTMLInputElement.prototype,'value');d.set.call(e,v);e.dispatchEvent(new Event('input',{bubbles:true}));e.dispatchEvent(new Event('change',{bubbles:true}));}var ins=document.querySelectorAll('input');var n=null,q=null;for(var i=0;i<ins.length;i++){if(ins[i].name=='name'||ins[i].type=='text')n=n||ins[i];if(ins[i].name=='user_pin'||ins[i].type=='password')q=q||ins[i];}if(n&&q){setV(n,'\(esc(a))');setV(q,'\(esc(p))');setTimeout(function(){var bs=document.querySelectorAll('button,input[type=submit]');var b=null;for(var j=0;j<bs.length;j++){var t=(bs[j].innerText||bs[j].value||'').toLowerCase();if(t.indexOf('log')>=0||t.indexOf('sign')>=0){b=bs[j];break;}}if(b)b.click();else if(n.form)n.form.requestSubmit?n.form.requestSubmit():n.form.submit();},300);}'inputs:'+Array.prototype.map.call(ins,function(e){return e.type+':'+e.name;}).join(',');"
            webView.evaluateJavaScript(js) { [weak self] result, _ in
                if let r = result as? String {
                    self?.status.stringValue = r
                    if r.range(of: "text:") == nil && r.range(of: "password:") == nil && tries > 0 {
                        DispatchQueue.main.asyncAfter(deadline: .now() + 1) { self?.fill(a: a, p: p, tries: tries - 1) }
                        return
                    }
                }
                DispatchQueue.main.asyncAfter(deadline: .now() + 4) {
                    if self?.finished == false { self?.status.stringValue = "Check card/PIN, try again" }
                }
            }
    }

    private func checkSession(url: URL) {
        guard let host = url.host, host.hasSuffix("bibliocommons.com"), !checking else { return }
        checking = true
        SessionGrabber.grab { [weak self] result in
            DispatchQueue.main.async {
                guard let s = self else { return }
                s.checking = false
                switch result {
                case .success(let session): s.finished = true; s.window?.close(); s.onSession(session)
                case .failure(let e): s.status.stringValue = (e as? ClientError)?.message ?? e.localizedDescription
                }
            }
        }
    }
}
