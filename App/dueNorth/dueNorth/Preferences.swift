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
    let primary: NSColor
    let secondary: NSColor
    let section: NSColor
    var card: NSColor { return primary.withAlphaComponent(0.07) }
    var cardBorder: NSColor { return primary.withAlphaComponent(0.12) }

    var appearance: NSAppearance? {
        guard let n = appearanceName else { return nil }
        return NSAppearance(named: n)
    }

    private static let lightPrimary = NSColor(calibratedWhite: 0.08, alpha: 1)
    private static let lightSecondary = NSColor(calibratedWhite: 0.20, alpha: 0.75)
    private static let lightSection = NSColor(calibratedWhite: 0.10, alpha: 0.60)
    private static let darkPrimary = NSColor(calibratedWhite: 1.0, alpha: 0.95)
    private static let darkSecondary = NSColor(calibratedWhite: 1.0, alpha: 0.72)
    private static let darkSection = NSColor(calibratedWhite: 1.0, alpha: 0.58)

    static let all: [Theme] = [
        Theme(name: "Classic", appearanceName: nil, tint: nil,
              primary: lightPrimary, secondary: lightSecondary, section: lightSection),
        Theme(name: "Midnight", appearanceName: .vibrantDark,
              tint: NSColor(calibratedRed: 0.16, green: 0.12, blue: 0.40, alpha: 0.38),
              primary: NSColor(calibratedRed: 0.84, green: 0.89, blue: 1.00, alpha: 1.0),
              secondary: NSColor(calibratedRed: 0.62, green: 0.70, blue: 0.90, alpha: 0.88),
              section: NSColor(calibratedRed: 1.00, green: 0.78, blue: 0.42, alpha: 0.90)),
        Theme(name: "Ocean", appearanceName: .vibrantDark,
              tint: NSColor(calibratedRed: 0.10, green: 0.35, blue: 0.85, alpha: 0.30),
              primary: darkPrimary, secondary: darkSecondary, section: darkSection),
        Theme(name: "Sunset", appearanceName: .vibrantDark,
              tint: NSColor(calibratedRed: 0.95, green: 0.40, blue: 0.20, alpha: 0.28),
              primary: darkPrimary, secondary: darkSecondary, section: darkSection),
        Theme(name: "Paper", appearanceName: .vibrantLight,
              tint: NSColor(calibratedRed: 1.0, green: 0.96, blue: 0.85, alpha: 0.45),
              primary: NSColor(calibratedRed: 0.20, green: 0.14, blue: 0.08, alpha: 1),
              secondary: NSColor(calibratedRed: 0.28, green: 0.20, blue: 0.12, alpha: 0.80),
              section: NSColor(calibratedRed: 0.28, green: 0.20, blue: 0.12, alpha: 0.65))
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
    static var staySignedIn: Bool {
        get { return defaults.object(forKey: "staySignedIn") as? Bool ?? true }
        set { defaults.set(newValue, forKey: "staySignedIn"); notify() }
    }
    static var windowMode: WindowMode {
        get { return WindowMode(rawValue: defaults.integer(forKey: "windowMode")) ?? .alwaysOnTop }
        set { defaults.set(newValue.rawValue, forKey: "windowMode"); notify() }
    }

    private static func notify() {
        NotificationCenter.default.post(name: didChange, object: nil)
    }
}
