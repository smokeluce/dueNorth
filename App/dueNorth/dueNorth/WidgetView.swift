import Cocoa
import dueNorthCore

final class WidgetView: NSVisualEffectView {

    private let theme: Theme
    private let onTogglePin: () -> Void
    private let cornerRadius: CGFloat = 16

    private let onRenew: (Loan) -> Void
    private let onCancel: (Hold) -> Void

    init(loans: [Loan], holds: [Hold], theme: Theme, rounded: Bool,
         mode: WindowMode, status: String = "",
         onTogglePin: @escaping () -> Void,
         onRenew: @escaping (Loan) -> Void = { _ in },
         onCancel: @escaping (Hold) -> Void = { _ in }) {
        self.theme = theme
        self.onTogglePin = onTogglePin
        self.onRenew = onRenew
        self.onCancel = onCancel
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
        if soon > 0 {
            stack.addArrangedSubview(label("\(soon) due soon",
                                           font: NSFont.systemFont(ofSize: 12),
                                           color: theme.secondary))
        }

        stack.addArrangedSubview(sectionLabel("CHECKED OUT"))
        if loans.isEmpty {
            stack.addArrangedSubview(label("✅ No items checked out",
                                           font: NSFont.systemFont(ofSize: 12),
                                           color: theme.secondary))
        }
        for loan in loans.sorted(by: { $0.dueDate < $1.dueDate }) {
            stack.addArrangedSubview(card(row(color: color(for: urgency(for: loan)),
                                         title: loan.title,
                                         detail: dueText(loan),
                                         buttonTitle: loan.renewable ? "Renew" : nil,
                                         action: { [weak self] in self?.onRenew(loan) })))
        }

        stack.addArrangedSubview(sectionLabel("HOLDS"))
        for hold in holds {
            let (c, d) = holdInfo(hold)
            stack.addArrangedSubview(card(row(color: c, title: hold.title, detail: d,
                                         buttonTitle: "Cancel",
                                         action: { [weak self] in self?.onCancel(hold) })))
        }

        if !status.isEmpty {
            stack.addArrangedSubview(label(status,
                                           font: NSFont.systemFont(ofSize: 11),
                                           color: theme.secondary))
        }

        addPinButton(mode: mode)
    }

    required init?(coder decoder: NSCoder) { fatalError("not used") }

    // MARK: pin button

    private func addPinButton(mode: WindowMode) {
        let pinned = (mode == .alwaysOnTop)
        let pin = PinView()
        pin.alpha = pinned ? 1.0 : 0.40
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

    private func card(_ inner: NSView) -> NSView {
        let c = NSView()
        c.wantsLayer = true
        c.layer?.backgroundColor = theme.card.cgColor
        c.layer?.borderColor = theme.cardBorder.cgColor
        c.layer?.borderWidth = 1
        c.layer?.cornerRadius = 12
        c.translatesAutoresizingMaskIntoConstraints = false
        inner.translatesAutoresizingMaskIntoConstraints = false
        c.addSubview(inner)
        NSLayoutConstraint.activate([
            inner.topAnchor.constraint(equalTo: c.topAnchor, constant: 8),
            inner.bottomAnchor.constraint(equalTo: c.bottomAnchor, constant: -8),
            inner.leadingAnchor.constraint(equalTo: c.leadingAnchor, constant: 10),
            inner.trailingAnchor.constraint(equalTo: c.trailingAnchor, constant: -10),
            c.widthAnchor.constraint(equalToConstant: 304)
        ])
        return c
    }

    private func row(color: NSColor, title: String, detail: String,
                     buttonTitle: String? = nil, action: (() -> Void)? = nil) -> NSView {
        let dot = NSView()
        dot.wantsLayer = true
        dot.layer?.backgroundColor = color.cgColor
        dot.layer?.cornerRadius = 4
        dot.translatesAutoresizingMaskIntoConstraints = false
        dot.widthAnchor.constraint(equalToConstant: 8).isActive = true
        dot.heightAnchor.constraint(equalToConstant: 8).isActive = true

        let t = label(title, font: NSFont.systemFont(ofSize: 13, weight: .medium), color: theme.primary)
        let d = label(detail, font: NSFont.systemFont(ofSize: 11), color: theme.secondary)

        t.toolTip = title
        d.toolTip = title
        let text = NSStackView(views: [t, d])
        text.orientation = .vertical
        text.alignment = .leading
        text.spacing = 1
        text.setContentHuggingPriority(.defaultLow, for: .horizontal)

        var views: [NSView] = [dot, text]
        if let buttonTitle = buttonTitle, let action = action {
            let b = PillButton(title: buttonTitle, theme: theme, action: action)
            b.setContentHuggingPriority(.required, for: .horizontal)
            views.append(b)
        }
        let h = NSStackView(views: views)
        h.orientation = .horizontal
        h.alignment = .centerY
        h.distribution = .fill
        h.spacing = 10
        h.toolTip = title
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


/// A pin drawn straight onto its parent: no text field, no layer, no box.
/// Opacity is applied while drawing, so vibrancy never sees a separate rectangle.
final class PinView: NSView {
    var onClick: (() -> Void)?
    var alpha: CGFloat = 1.0 { didSet { needsDisplay = true } }

    private let glyph = NSAttributedString(string: "\u{1F4CC}",
                                           attributes: [.font: NSFont.systemFont(ofSize: 14)])

    override var intrinsicContentSize: NSSize {
        let s = glyph.size()
        return NSSize(width: ceil(s.width), height: ceil(s.height))
    }

    override var isOpaque: Bool { return false }
    override var mouseDownCanMoveWindow: Bool { return false }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { return true }
    override func mouseDown(with event: NSEvent) { onClick?() }
    override func resetCursorRects() { addCursorRect(bounds, cursor: .pointingHand) }

    override func draw(_ dirtyRect: NSRect) {
        let g = glyph
        let image = NSImage(size: bounds.size, flipped: false) { _ in
            g.draw(at: .zero)
            return true
        }
        image.draw(in: bounds, from: .zero, operation: .sourceOver, fraction: alpha)
    }
}


final class PillButton: NSView {
    private let action: () -> Void
    private let text: NSAttributedString
    private let theme: Theme

    init(title: String, theme: Theme, action: @escaping () -> Void) {
        self.action = action
        self.theme = theme
        self.text = NSAttributedString(string: title, attributes: [
            .font: NSFont.systemFont(ofSize: 11, weight: .semibold),
            .foregroundColor: theme.primary])
        super.init(frame: .zero)
        wantsLayer = true
        layer?.backgroundColor = theme.primary.withAlphaComponent(0.10).cgColor
        layer?.borderColor = theme.primary.withAlphaComponent(0.18).cgColor
        layer?.borderWidth = 1
        layer?.cornerRadius = 9
        translatesAutoresizingMaskIntoConstraints = false
    }
    required init?(coder decoder: NSCoder) { fatalError("not used") }
    override var intrinsicContentSize: NSSize {
        let s = text.size()
        return NSSize(width: ceil(s.width) + 18, height: 22)
    }
    override var mouseDownCanMoveWindow: Bool { return false }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { return true }
    override func mouseDown(with event: NSEvent) { action() }
    override func resetCursorRects() { addCursorRect(bounds, cursor: .pointingHand) }
    override func draw(_ dirtyRect: NSRect) {
        let s = text.size()
        text.draw(at: NSPoint(x: (bounds.width - s.width) / 2, y: (bounds.height - s.height) / 2))
    }
}
