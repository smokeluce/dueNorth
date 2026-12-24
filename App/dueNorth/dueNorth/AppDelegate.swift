import Cocoa
import dueNorthCore

@NSApplicationMain
class AppDelegate: NSObject, NSApplicationDelegate {

    private var statusItem: NSStatusItem!
    private var widgetWindow: WidgetWindow!
    private var prefsController: PreferencesWindowController?
    private var signInController: SignInWindowController?
    private var searchController: SearchWindowController?
    private var refreshTimer: Timer?
    private var toastWindow: NSWindow?

    private let data = LiveData()
    private var shownLoans: [Loan] = []
    private var shownHolds: [Hold] = []
    private var shownStatus = ""

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(UserDefaults.standard.bool(forKey: "showDockIcon") ? .regular : .accessory)
        widgetWindow = WidgetWindow(contentRect: NSRect(x: 0, y: 0, width: 340, height: 440),
                                    styleMask: [.borderless], backing: .buffered, defer: false)
        widgetWindow.isOpaque = false
        widgetWindow.backgroundColor = .clear
        widgetWindow.hasShadow = true
        widgetWindow.isMovableByWindowBackground = true
        widgetWindow.isReleasedWhenClosed = false
        if !widgetWindow.setFrameUsingName("dueNorthWidget") { widgetWindow.center() }
        widgetWindow.setFrameAutosaveName("dueNorthWidget")

        applyPreferences()
        if KeychainStore.load() == nil { widgetWindow.makeKeyAndOrderFront(nil) }

        NotificationCenter.default.addObserver(self, selector: #selector(applyPreferences),
                                               name: Preferences.didChange, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(dataChanged),
                                               name: LiveData.didUpdate, object: nil)

        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        statusItem.button?.target = self
        statusItem.button?.action = #selector(statusClicked)
        statusItem.button?.sendAction(on: [.leftMouseUp, .rightMouseUp])
        updateStatusTitle()

        if let item = NSApp.mainMenu?.items.first?.submenu?.items.first(where: { $0.title.hasPrefix("Preferences") }) {
            item.target = self
            item.action = #selector(showPreferences)
        }

        data.onNeedsSignIn = { [weak self] in self?.showSignIn() }
        data.start()

        scheduleRefreshTimer()
        NSWorkspace.shared.notificationCenter.addObserver(
            self, selector: #selector(systemDidWake),
            name: NSWorkspace.didWakeNotification, object: nil)
    }

    // MARK: widget

    /// Stay signed in: refresh every 5 minutes, which also keeps the library
    /// session alive (observed to survive at least 30 minutes idle).
    /// Off: relaxed 30-minute refresh, session may expire between refreshes.
    private func scheduleRefreshTimer() {
        refreshTimer?.invalidate()
        let interval: TimeInterval = Preferences.staySignedIn ? 300 : 1800
        refreshTimer = Timer.scheduledTimer(timeInterval: interval, target: self,
                                            selector: #selector(refreshNow),
                                            userInfo: nil, repeats: true)
    }

    @objc private func systemDidWake() {
        if Preferences.staySignedIn { data.refresh() }
        scheduleRefreshTimer()
    }

    @objc private func applyPreferences() {
        scheduleRefreshTimer()
        let mode = Preferences.windowMode
        shownLoans = data.loans
        shownHolds = data.holds

        let view = WidgetView(loans: data.loans, holds: data.holds,
                              theme: Theme.named(Preferences.themeName),
                              rounded: Preferences.roundedCorners,
                              mode: mode,
                              status: data.statusText,
                              onTogglePin: {
                                  Preferences.windowMode =
                                      (Preferences.windowMode == .alwaysOnTop) ? .desktop : .alwaysOnTop
                              },
                              onRenew: { [weak self] loan in self?.data.renew(loan) },
                              onCancel: { [weak self] hold in self?.data.cancel(hold) })
        widgetWindow.contentView = view
        fitWindow(to: view)

        switch mode {
        case .alwaysOnTop:
            widgetWindow.level = .floating
            widgetWindow.collectionBehavior = []
        case .desktop:
            widgetWindow.level = NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.desktopIconWindow)) + 1)
            widgetWindow.collectionBehavior = [.canJoinAllSpaces, .stationary]
        case .normal:
            widgetWindow.level = .normal
            widgetWindow.collectionBehavior = []
        }
        DispatchQueue.main.async { self.widgetWindow.invalidateShadow() }
    }

    /// Sizes the window to the content, keeping its top edge where it was.
    private func fitWindow(to view: NSView) {
        view.layoutSubtreeIfNeeded()
        guard let stack = view.subviews.compactMap({ $0 as? NSStackView }).first else { return }
        let height = min(max(stack.fittingSize.height + 36, 160), 760)
        var frame = widgetWindow.frame
        let top = frame.maxY
        frame.size = NSSize(width: 340, height: height)
        frame.origin.y = top - height
        widgetWindow.setFrame(frame, display: true)
    }

    @objc private func dataChanged() {
        if data.loans != shownLoans || data.holds != shownHolds || data.statusText != shownStatus {
            shownStatus = data.statusText
            applyPreferences()
        }
        updateStatusTitle()
    }

    private func updateStatusTitle() {
        let due = data.loans.filter { urgency(for: $0) != .fine }.count
        statusItem.button?.title = due > 0 ? "\u{1F4DA} \(due)" : "\u{1F4DA}"
    }

    // MARK: status item and menu

    @objc private func statusClicked() {
        if NSApp.currentEvent?.type == .rightMouseUp { showMenu() } else { toggleWidget() }
    }

    private func showMenu() {
        let menu = NSMenu()

        let status = menu.addItem(withTitle: data.statusText, action: nil, keyEquivalent: "")
        status.isEnabled = false
        menu.addItem(NSMenuItem.separator())

        let toggle = menu.addItem(withTitle: widgetWindow.isVisible ? "Hide widget" : "Show widget",
                                  action: #selector(toggleWidget), keyEquivalent: "")
        toggle.target = self

        let refresh = menu.addItem(withTitle: "Refresh now", action: #selector(refreshNow), keyEquivalent: "r")
        refresh.target = self

        let search = menu.addItem(withTitle: "Search catalog...", action: #selector(showSearch), keyEquivalent: "f")
        search.target = self

        let signIn = menu.addItem(withTitle: "Sign in...", action: #selector(signInNow), keyEquivalent: "")
        signIn.target = self
        if data.isSignedIn {
            let out = menu.addItem(withTitle: "Sign out", action: #selector(signOutNow), keyEquivalent: "")
            out.target = self
        }

        menu.addItem(NSMenuItem.separator())
        let prefs = menu.addItem(withTitle: "Preferences...", action: #selector(showPreferences), keyEquivalent: ",")
        prefs.target = self
        menu.addItem(NSMenuItem.separator())
        let dock = menu.addItem(withTitle: "Show Dock icon", action: #selector(toggleDock), keyEquivalent: "")
        dock.target = self
        dock.state = UserDefaults.standard.bool(forKey: "showDockIcon") ? .on : .off
        menu.addItem(withTitle: "Quit dueNorth", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")

        statusItem.menu = menu
        statusItem.button?.performClick(nil)
        statusItem.menu = nil
    }

    @objc private func toggleWidget() {
        if widgetWindow.isVisible {
            widgetWindow.orderOut(nil)
        } else {
            widgetWindow.makeKeyAndOrderFront(nil)
        }
    }

    @objc private func toggleDock() {
        let show = !UserDefaults.standard.bool(forKey: "showDockIcon")
        UserDefaults.standard.set(show, forKey: "showDockIcon")
        NSApp.setActivationPolicy(show ? .regular : .accessory)
        if show { NSApp.activate(ignoringOtherApps: true) }
    }
    @objc private func refreshNow() { data.refresh() }
    @objc private func showSearch() {
        if searchController == nil { searchController = SearchWindowController(data: data) }
        NSApp.activate(ignoringOtherApps: true)
        searchController?.showWindow(nil)
    }
    @objc private func signInNow() { showSignIn(forceWindow: true) }
    @objc private func signOutNow() { data.signOut() }

    @objc private func showPreferences() {
        if prefsController == nil { prefsController = PreferencesWindowController() }
        NSApp.activate(ignoringOtherApps: true)
        prefsController?.showWindow(nil)
    }

    // MARK: sign-in

    private func showSignIn(forceWindow: Bool = false) {
        if let existing = signInController, existing.window?.isVisible == true {
            NSApp.activate(ignoringOtherApps: true)
            existing.window?.makeKeyAndOrderFront(nil)
            return
        }
        let controller = SignInWindowController { [weak self] session in
            self?.hideToast()
            self?.widgetWindow.makeKeyAndOrderFront(nil)
            self?.data.adopt(session)
        }
        signInController = controller
        if !forceWindow && KeychainStore.load() != nil {
            showToast("dueNorth logging in\u{2026}")
            DispatchQueue.main.asyncAfter(deadline: .now() + 20) { [weak self] in self?.hideToast() }
        } else {
            controller.show()
        }
    }

    private func showToast(_ text: String) {
        hideToast()
        guard let screen = NSScreen.main else { return }
        let w: CGFloat = 280, h: CGFloat = 36
        let frame = NSRect(x: screen.visibleFrame.midX - w / 2,
                           y: screen.visibleFrame.minY + 24, width: w, height: h)
        let win = NSWindow(contentRect: frame, styleMask: [.borderless],
                           backing: .buffered, defer: false)
        win.isOpaque = false
        win.backgroundColor = .clear
        win.level = .floating
        win.ignoresMouseEvents = true
        win.alphaValue = 0.72
        let effect = NSVisualEffectView(frame: NSRect(x: 0, y: 0, width: w, height: h))
        effect.material = .popover
        effect.blendingMode = .behindWindow
        effect.state = .active
        effect.wantsLayer = true
        effect.layer?.cornerRadius = 18
        effect.layer?.masksToBounds = true
        let mask = NSImage(size: NSSize(width: 37, height: 37), flipped: false) { rect in
            NSColor.black.set()
            NSBezierPath(roundedRect: rect, xRadius: 18, yRadius: 18).fill()
            return true
        }
        mask.capInsets = NSEdgeInsets(top: 18, left: 18, bottom: 18, right: 18)
        mask.resizingMode = .stretch
        effect.maskImage = mask
        let label = NSTextField(labelWithString: text)
        label.font = NSFont.systemFont(ofSize: 13, weight: .medium)
        label.alignment = .center
        label.frame = NSRect(x: 0, y: 9, width: w, height: 18)
        effect.addSubview(label)
        win.contentView = effect
        win.orderFrontRegardless()
        toastWindow = win
    }

    private func hideToast() {
        toastWindow?.orderOut(nil)
        toastWindow = nil
    }
}
