import Cocoa
import dueNorthCore

@NSApplicationMain
class AppDelegate: NSObject, NSApplicationDelegate {

    private var statusItem: NSStatusItem!
    private var widgetWindow: WidgetWindow!
    private var prefsController: PreferencesWindowController?

    func applicationDidFinishLaunching(_ notification: Notification) {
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
        widgetWindow.makeKeyAndOrderFront(nil)
        NotificationCenter.default.addObserver(self, selector: #selector(applyPreferences),
                                               name: Preferences.didChange, object: nil)

        let due = MockData.loans.filter { urgency(for: $0) != .fine }.count
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        statusItem.button?.title = due > 0 ? "📚 \(due)" : "📚"
        statusItem.button?.target = self
        statusItem.button?.action = #selector(statusClicked)
        statusItem.button?.sendAction(on: [.leftMouseUp, .rightMouseUp])

        if let item = NSApp.mainMenu?.items.first?.submenu?.items.first(where: { $0.title.hasPrefix("Preferences") }) {
            item.target = self
            item.action = #selector(showPreferences)
        }
    }

    @objc private func applyPreferences() {
        let mode = Preferences.windowMode
        widgetWindow.contentView = WidgetView(loans: MockData.loans, holds: MockData.holds,
                                              theme: Theme.named(Preferences.themeName),
                                              rounded: Preferences.roundedCorners,
                                              mode: mode,
                                              onTogglePin: {
                                                  Preferences.windowMode =
                                                      (Preferences.windowMode == .alwaysOnTop) ? .desktop : .alwaysOnTop
                                              })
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

    @objc private func statusClicked() {
        if NSApp.currentEvent?.type == .rightMouseUp { showMenu() } else { toggleWidget() }
    }

    private func showMenu() {
        let menu = NSMenu()
        let toggle = menu.addItem(withTitle: widgetWindow.isVisible ? "Hide widget" : "Show widget",
                                  action: #selector(toggleWidget), keyEquivalent: "")
        toggle.target = self
        let prefs = menu.addItem(withTitle: "Preferences…", action: #selector(showPreferences), keyEquivalent: ",")
        prefs.target = self
        menu.addItem(NSMenuItem.separator())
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

    @objc private func showPreferences() {
        if prefsController == nil { prefsController = PreferencesWindowController() }
        NSApp.activate(ignoringOtherApps: true)
        prefsController?.showWindow(nil)
    }
}
