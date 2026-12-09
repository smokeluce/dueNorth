//
//  PreferencesWindowController.swift
//  dueNorth
//
//  Created by Paul Swonger on 12/9/26.
//  Copyright © 2026 covidinsane. All rights reserved.
//

import Cocoa

final class WidgetWindow: NSWindow {
    override var canBecomeKey: Bool { return true }
}

final class PreferencesWindowController: NSWindowController {
    private let themePopup = NSPopUpButton(frame: .zero, pullsDown: false)
    private let modePopup = NSPopUpButton(frame: .zero, pullsDown: false)
    private let roundedCheck = NSButton(checkboxWithTitle: "Rounded corners", target: nil, action: nil)
    
    init() {
        let w = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 420, height: 170),
                         styleMask: [.titled, .closable], backing: .buffered, defer: false)
        w.title = "dueNorth Preferences"
        w.isReleasedWhenClosed = false
        super.init(window: w)
        buildUI()
        w.center()
    }
    
    required init?(coder: NSCoder) { fatalError("not used") }
    
    private func buildUI() {
        themePopup.addItems(withTitles: Theme.all.map { $0.name })
        themePopup.selectItem(withTitle: Preferences.themeName)
        themePopup.target = self
        themePopup.action = #selector(themeChanged)
        
        modePopup.addItems(withTitles: WindowMode.all.map { $0.title })
        modePopup.selectItem(at: Preferences.windowMode.rawValue)
        modePopup.target = self
        modePopup.action = #selector(modeChanged)
        
        roundedCheck.state = Preferences.roundedCorners ? .on : .off
        roundedCheck.target = self
        roundedCheck.action = #selector(roundedChanged)
        
        let rows = NSStackView(views: [labeled("Theme", themePopup),
                                       labeled("Window", modePopup),
                                       labeled("", roundedCheck)])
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
    @objc private func roundedChanged() {
        Preferences.roundedCorners = (roundedCheck.state == .on)
    }
}
