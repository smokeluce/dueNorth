import Cocoa
import dueNorthCore

final class WidgetView: NSVisualEffectView {

    private let theme: Theme
    private let onTogglePin: () -> Void
    private let cornerRadius: CGFloat = 16

    init(loans: [Loan], holds: [Hold], theme: Theme, rounded: Bool,
         mode: WindowMode, onTogglePin: @escaping () -> Void) {
        self.theme = theme
        self.onTogglePin = onTogglePin
        super.init(frame: NSRect(x: 0, y: 0, width: 340, height: 440))
        material = .popover
        blendingMode = .behindWindow
        state = .active
        appearance = theme.appearance
        maskImage = rounded ? WidgetView.roundedMask(radius: cornerRadius) : nil

        if let tint = theme.tint {
            let tintView = NSView(frame: bounds)
            tintView.autoresizingMask = [.width, .height]
            tintView.wantsLayer = true
            tintView.layer?.backgroundColor = tint.cgColor
            tintView.layer?.cornerRadius = rounded ? cornerRadius : 0
            tintView.layer?.masksToBounds = true
            addSubview(tintView)
        }

        let stack = NSStackView()
        stack.orientation = .vertical
        stack.alignment = .leading
        stack.spacing = 10
        stack.translatesAutoresizingMaskIntoConstraints = false
        addSubview(stack)
        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: topAnchor, constant: 18),
            stack.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 18),
            stack.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -18)
        ])

        let soon = loans.filter {
            let u = urgency(for: $0)
            return u == .overdue || u == .dueToday || u == .soon
        }.count

        stack.addArrangedSubview(label("dueNorth",
                                       font: NSFont.systemFont(ofSize: 20, weight: .bold),
                                       color: theme.primary))
        stack.addArrangedSubview(label(soon == 0 ? "Nothing due soon" : "\(soon) due soon",
                                       font: NSFont.systemFont(ofSize: 12),
                                       color: theme.secondary))

        stack.addArrangedSubview(sectionLabel("CHECKED OUT"))
        for loan in loans.sorted(by: { $0.dueDate < $1.dueDate }) {
            stack.addArrangedSubview(row(color: color(for: urgency(for: loan)),
                                         title: loan.title,
                                         detail: dueText(loan)))
        }

        stack.addArrangedSubview(sectionLabel("HOLDS"))
        for hold in holds {
            let (c, d) = holdInfo(hold)
            stack.addArrangedSubview(row(color: c, title: hold.title, detail: d))
        }

        addPinButton(mode: mode)
    }

    required init?(coder decoder: NSCoder) { fatalError("not used") }

    // MARK: pin button

    private func addPinButton(mode: WindowMode) {
        let pinned = (mode == .alwaysOnTop)
        let pin = PinLabel(labelWithString: "\U0001F4CC")
        pin.font = NSFont.systemFont(ofSize: 14)
        pin.drawsBackground = false
        pin.isBezeled = false
        pin.isBordered = false
        pin.alphaValue = pinned ? 1.0 : 0.40
        pin.toolTip = pinned ? "Pinned on top. Click to send to desktop."
                             : "On desktop. Click to float on top."
        pin.onClick = { [weak self] in self?.onTogglePin() }
        pin.translatesAutoresizingMaskIntoConstraints = false
        addSubview(pin)
        NSLayoutConstraint.activate([
            pin.topAnchor.constraint(equalTo: topAnchor, constant: 14),
            pin.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -14)
        ])
    }

    // MARK: shape

    private static func roundedMask(radius: CGFloat) -> NSImage {
        let edge = radius * 2 + 1
        let image = NSImage(size: NSSize(width: edge, height: edge), flipped: false) { rect in
            NSColor.black.set()
            NSBezierPath(roundedRect: rect, xRadius: radius, yRadius: radius).fill()
            return true
        }
        image.capInsets = NSEdgeInsets(top: radius, left: radius, bottom: radius, right: radius)
        image.resizingMode = .stretch
        return image
    }

    // MARK: building blocks

    private func label(_ text: String, font: NSFont, color: NSColor) -> NSTextField {
        let l = NSTextField(labelWithString: text)
        l.font = font
        l.textColor = color
        l.drawsBackground = false
        l.backgroundColor = .clear
        l.isBezeled = false
        l.isBordered = false
        l.isEditable = false
        l.isSelectable = false
        l.lineBreakMode = .byTruncatingTail
        return l
    }

    private func sectionLabel(_ text: String) -> NSTextField {
        return label(text, font: NSFont.systemFont(ofSize: 10, weight: .bold), color: theme.section)
    }

    private func row(color: NSColor, title: String, detail: String) -> NSView {
        let dot = NSView()
        dot.wantsLayer = true
        dot.layer?.backgroundColor = color.cgColor
        dot.layer?.cornerRadius = 4
        dot.translatesAutoresizingMaskIntoConstraints = false
        dot.widthAnchor.constraint(equalToConstant: 8).isActive = true
        dot.heightAnchor.constraint(equalToConstant: 8).isActive = true

        let t = label(title, font: NSFont.systemFont(ofSize: 13, weight: .medium), color: theme.primary)
        let d = label(detail, font: NSFont.systemFont(ofSize: 11), color: theme.secondary)

        let text = NSStackView(views: [t, d])
        text.orientation = .vertical
        text.alignment = .leading
        text.spacing = 1

        let h = NSStackView(views: [dot, text])
        h.orientation = .horizontal
        h.alignment = .centerY
        h.spacing = 10
        return h
    }

    // MARK: formatting

    private func color(for u: DueUrgency) -> NSColor {
        switch u {
        case .overdue: return .systemRed
        case .dueToday: return .systemOrange
        case .soon: return .systemYellow
        case .fine: return .systemGreen
        }
    }

    private func dueText(_ loan: Loan) -> String {
        let cal = Calendar.current
        let days = cal.dateComponents([.day],
                                      from: cal.startOfDay(for: Date()),
                                      to: cal.startOfDay(for: loan.dueDate)).day ?? 0
        let f = DateFormatter()
        f.dateFormat = "EEE, MMM d"
        let when = f.string(from: loan.dueDate)
        switch days {
        case ..<0: return "Overdue since \(when)"
        case 0: return "Due today"
        case 1: return "Due tomorrow, \(when)"
        default: return "Due \(when) (\(days) days)"
        }
    }

    private func holdInfo(_ hold: Hold) -> (NSColor, String) {
        switch hold.status {
        case .readyForPickup: return (.systemGreen, "Ready for pickup")
        case .waiting(let position): return (.systemGray, "#\(position) in line")
        case .other(let s): return (.systemGray, s)
        }
    }
}

/// A bare emoji that acts as a button: no border, no background, no highlight edges.
final class PinLabel: NSTextField {
    var onClick: (() -> Void)?
    override var mouseDownCanMoveWindow: Bool { return false }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { return true }
    override func mouseDown(with event: NSEvent) { onClick?() }
    override func resetCursorRects() { addCursorRect(bounds, cursor: .pointingHand) }
}
