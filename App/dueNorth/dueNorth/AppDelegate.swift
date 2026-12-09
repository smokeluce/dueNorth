import Cocoa
import dueNorthCore

@NSApplicationMain
class AppDelegate: NSObject, NSApplicationDelegate {
    
    private var statusItem: NSStatusItem!
    private var widgetWindow: NSWindow!
    
    func applicationDidFinishLaunching(_ notification: Notification) {
        let loans = MockData.loans
        let widget = WidgetView(loans: loans, holds: MockData.holds)
        
        widgetWindow = NSWindow(contentRect: widget.frame,
                                styleMask: [.borderless],
                                backing: .buffered, defer: false)
        widgetWindow.contentView = widget
        widgetWindow.isOpaque = false
        widgetWindow.backgroundColor = .clear
        widgetWindow.hasShadow = true
        widgetWindow.isMovableByWindowBackground = true
        widgetWindow.level = .floating
        widgetWindow.isReleasedWhenClosed = false
        widgetWindow.center()
        widgetWindow.makeKeyAndOrderFront(nil)
        
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        let due = loans.filter { urgency(for: $0) != .fine }.count
        statusItem.button?.title = due > 0 ? "📚 \(due)" : "📚"
        statusItem.button?.target = self
        statusItem.button?.action = #selector(toggleWidget)
    }
    
    @objc private func toggleWidget() {
        if widgetWindow.isVisible {
            widgetWindow.orderOut(nil)
        } else {
            widgetWindow.makeKeyAndOrderFront(nil)
            NSApp.activate(ignoringOtherApps: true)
        }
    }
}
