import Cocoa
import dueNorthCore

final class WidgetView: NSVisualEffectView {
    
    init(loans: [Loan], holds: [Hold], theme: Theme, rounded: Bool) {
        super.init(frame: NSRect(x: 0, y: 0, width: 340, height: 440))
        material = .popover
        blendingMode = .behindWindow
        state = .active
        appearance = theme.appearance
        wantsLayer = true
        layer?.cornerRadius = rounded ? 16 : 0
        layer?.masksToBounds = true
        
        if let tint = theme.tint {
            let tintView = NSView(frame: bounds)
            tintView.autoresizingMask = [.width, .height]
            tintView.wantsLayer = true
            tintView.layer?.backgroundColor = tint.cgColor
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
        
        let title = NSTextField(labelWithString: "dueNorth")
        title.font = NSFont.systemFont(ofSize: 20, weight: .bold)
        let subtitle = NSTextField(labelWithString: soon == 0 ? "Nothing due soon" : "\(soon) due soon")
        subtitle.font = NSFont.systemFont(ofSize: 12)
        subtitle.textColor = .secondaryLabelColor
        stack.addArrangedSubview(title)
        stack.addArrangedSubview(subtitle)
        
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
    }
    
    required init?(coder decoder: NSCoder) { fatalError("not used") }
    
    // MARK: helpers
    
    private func sectionLabel(_ text: String) -> NSTextField {
        let l = NSTextField(labelWithString: text)
        l.font = NSFont.systemFont(ofSize: 10, weight: .semibold)
        l.textColor = .tertiaryLabelColor
        return l
    }
    
    private func row(color: NSColor, title: String, detail: String) -> NSView {
        let dot = NSView()
        dot.wantsLayer = true
        dot.layer?.backgroundColor = color.cgColor
        dot.layer?.cornerRadius = 4
        dot.translatesAutoresizingMaskIntoConstraints = false
        dot.widthAnchor.constraint(equalToConstant: 8).isActive = true
        dot.heightAnchor.constraint(equalToConstant: 8).isActive = true
        
        let t = NSTextField(labelWithString: title)
        t.font = NSFont.systemFont(ofSize: 13, weight: .medium)
        t.lineBreakMode = .byTruncatingTail
        let d = NSTextField(labelWithString: detail)
        d.font = NSFont.systemFont(ofSize: 11)
        d.textColor = .secondaryLabelColor
        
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
