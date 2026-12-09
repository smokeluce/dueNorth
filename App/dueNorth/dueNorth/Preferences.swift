//
//  Preferences.swift
//  dueNorth
//
//  Created by Paul Swonger on 12/9/26.
//  Copyright © 2026 covidinsane. All rights reserved.
//

import Cocoa

enum WindowMode: Int {
    case alwaysOnTop, desktop, normal
    
    static let all: [WindowMode] = [.alwaysOnTop, .desktop, .normal]
    
    var title: String {
        switch self {
        case .alwaysOnTop: return "Always on top"
        case .desktop: return "Desktop widget (stays on bottom)"
        case .normal: return "Normal window"
        }
    }
}

struct Theme {
    let name: String
    let appearanceName: NSAppearance.Name?
    let tint: NSColor?
    
    var appearance: NSAppearance? {
        guard let n = appearanceName else { return nil }
        return NSAppearance(named: n)
    }
    
    static let all: [Theme] = [
        Theme(name: "Classic", appearanceName: nil, tint: nil),
        Theme(name: "Midnight", appearanceName: .vibrantDark, tint: nil),
        Theme(name: "Ocean", appearanceName: .vibrantDark,
              tint: NSColor(calibratedRed: 0.10, green: 0.35, blue: 0.85, alpha: 0.30)),
        Theme(name: "Sunset", appearanceName: .vibrantDark,
              tint: NSColor(calibratedRed: 0.95, green: 0.40, blue: 0.20, alpha: 0.28)),
        Theme(name: "Paper", appearanceName: .vibrantLight,
              tint: NSColor(calibratedRed: 1.0, green: 0.96, blue: 0.85, alpha: 0.45))
    ]
    
    static func named(_ name: String) -> Theme {
        return all.first { $0.name == name } ?? all[0]
    }
}

enum Preferences {
    static let didChange = Notification.Name("dueNorth.preferencesDidChange")
    private static let defaults = UserDefaults.standard
    
    static var themeName: String {
        get { return defaults.string(forKey: "themeName") ?? "Classic" }
        set { defaults.set(newValue, forKey: "themeName"); notify() }
    }
    static var roundedCorners: Bool {
        get { return defaults.object(forKey: "roundedCorners") as? Bool ?? true }
        set { defaults.set(newValue, forKey: "roundedCorners"); notify() }
    }
    static var windowMode: WindowMode {
        get { return WindowMode(rawValue: defaults.integer(forKey: "windowMode")) ?? .alwaysOnTop }
        set { defaults.set(newValue.rawValue, forKey: "windowMode"); notify() }
    }
    
    private static func notify() {
        NotificationCenter.default.post(name: didChange, object: nil)
    }
}
