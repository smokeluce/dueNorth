import Cocoa

final class WidgetWindow: NSWindow {
    override var canBecomeKey: Bool { return true }
}

final class PreferencesWindowController: NSWindowController {
    private let themePopup = NSPopUpButton(frame: .zero, pullsDown: false)
    private let modePopup = NSPopUpButton(frame: .zero, pullsDown: false)
    private let roundedCheck = NSButton(checkboxWithTitle: "Rounded corners", target: nil, action: nil)
    private let staySignedInCheck = NSButton(checkboxWithTitle: "Auto sign-in from Keychain (refresh 4 times a day)", target: nil, action: nil)

    init() {
        let w = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 420, height: 210),
                         styleMask: [.titled, .closable], backing: .buffered, defer: false)
        w.title = "dueNorth Preferences"
        w.isReleasedWhenClosed = false
        super.init(window: w)
        buildUI()
        syncFromPreferences()
        w.center()
        NotificationCenter.default.addObserver(self, selector: #selector(syncFromPreferences),
                                               name: Preferences.didChange, object: nil)
    }

    required init?(coder: NSCoder) { fatalError("not used") }

    deinit { NotificationCenter.default.removeObserver(self) }

    private func buildUI() {
        themePopup.addItems(withTitles: Theme.all.map { $0.name })
        themePopup.target = self
        themePopup.action = #selector(themeChanged)

        modePopup.addItems(withTitles: WindowMode.all.map { $0.title })
        modePopup.target = self
        modePopup.action = #selector(modeChanged)

        roundedCheck.target = self
        roundedCheck.action = #selector(roundedChanged)
        staySignedInCheck.target = self
        staySignedInCheck.action = #selector(staySignedInChanged)

        let rows = NSStackView(views: [labeled("Theme", themePopup),
                                       labeled("Window", modePopup),
                                       labeled("", roundedCheck),
                                       labeled("", staySignedInCheck)])
        rows.orientation = .vertical
        rows.alignment = .leading
        rows.spacing = 14
        rows.translatesAutoresizingMaskIntoConstraints = false

        let content = window!.contentView!
        content.addSubview(rows)
        NSLayoutConstraint.activate([
            rows.topAnchor.constraint(equalTo: content.topAnchor, constant: 24),
            rows.leadingAnchor.constraint(equalTo: content.leadingAnchor, constant: 24)
        ])
    }

    /// Keeps the controls in step with Preferences (e.g. when the widget's pin is clicked).
    @objc private func syncFromPreferences() {
        themePopup.selectItem(withTitle: Preferences.themeName)
        modePopup.selectItem(at: Preferences.windowMode.rawValue)
        roundedCheck.state = Preferences.roundedCorners ? .on : .off
        staySignedInCheck.state = Preferences.staySignedIn ? .on : .off
    }

    private func labeled(_ text: String, _ control: NSView) -> NSView {
        let label = NSTextField(labelWithString: text)
        label.alignment = .right
        label.translatesAutoresizingMaskIntoConstraints = false
        label.widthAnchor.constraint(equalToConstant: 70).isActive = true
        let row = NSStackView(views: [label, control])
        row.orientation = .horizontal
        row.spacing = 10
        return row
    }

    @objc private func themeChanged() {
        if let t = themePopup.titleOfSelectedItem { Preferences.themeName = t }
    }
    @objc private func modeChanged() {
        if let m = WindowMode(rawValue: modePopup.indexOfSelectedItem) { Preferences.windowMode = m }
    }
    @objc private func staySignedInChanged() {
        Preferences.staySignedIn = (staySignedInCheck.state == .on)
    }
    @objc private func roundedChanged() {
        Preferences.roundedCorners = (roundedCheck.state == .on)
    }
}
