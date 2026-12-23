import Cocoa
import dueNorthCore

final class SearchWindowController: NSWindowController {
    private let data: LiveData
    private let field = NSTextField()
    private let status = NSTextField(labelWithString: "")
    private let stack = NSStackView()
    private let detailText = NSTextField(labelWithString: "Select a result for details.")

    init(data: LiveData) {
        self.data = data
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 900, height: 600),
                              styleMask: [.titled, .closable, .resizable],
                              backing: .buffered, defer: false)
        window.title = "Search the catalog"
        window.minSize = NSSize(width: 760, height: 480)
        window.maxSize = NSSize(width: 1400, height: 1000)
        window.center()
        super.init(window: window)

        field.placeholderString = "Title, author, game..."
        field.target = self
        field.action = #selector(runSearch)
        let button = NSButton(title: "Search", target: self, action: #selector(runSearch))
        button.keyEquivalent = "\r"

        let top = NSStackView(views: [field, button])
        top.orientation = .horizontal
        top.spacing = 8

        stack.orientation = .vertical
        stack.alignment = .leading
        stack.distribution = .fill
        stack.spacing = 8

        let scroll = NSScrollView()
        scroll.hasVerticalScroller = true
        scroll.documentView = stack
        stack.autoresizingMask = [.width]
        stack.translatesAutoresizingMaskIntoConstraints = false
        scroll.translatesAutoresizingMaskIntoConstraints = false

        detailText.maximumNumberOfLines = 6
        detailText.lineBreakMode = .byWordWrapping
        detailText.cell?.wraps = true
        detailText.cell?.isScrollable = false
        detailText.font = NSFont.systemFont(ofSize: 12)
        detailText.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        let detailScroll = NSScrollView()
        detailScroll.hasVerticalScroller = true
        detailScroll.wantsLayer = true
        detailScroll.layer?.cornerRadius = 12
        detailScroll.layer?.borderWidth = 1
        detailScroll.layer?.borderColor = NSColor(calibratedWhite: 0.65, alpha: 1).cgColor
        detailScroll.layer?.backgroundColor = NSColor(calibratedWhite: 0.97, alpha: 1).cgColor
        detailScroll.layer?.masksToBounds = true
        detailScroll.drawsBackground = false
        detailScroll.documentView = detailText
        detailText.translatesAutoresizingMaskIntoConstraints = false
        let root = NSView()
        window.contentView = root
        for v in [top, status, scroll, detailScroll] { v.translatesAutoresizingMaskIntoConstraints = false; root.addSubview(v) }
        NSLayoutConstraint.activate([
            top.topAnchor.constraint(equalTo: root.topAnchor, constant: 14),
            top.leadingAnchor.constraint(equalTo: root.leadingAnchor, constant: 14),
            top.trailingAnchor.constraint(equalTo: root.trailingAnchor, constant: -14),
            status.topAnchor.constraint(equalTo: top.bottomAnchor, constant: 8),
            status.leadingAnchor.constraint(equalTo: root.leadingAnchor, constant: 14),
            scroll.topAnchor.constraint(equalTo: detailScroll.bottomAnchor, constant: 10),
            scroll.leadingAnchor.constraint(equalTo: root.leadingAnchor, constant: 14),
            scroll.bottomAnchor.constraint(equalTo: root.bottomAnchor, constant: -14),
            scroll.trailingAnchor.constraint(equalTo: root.trailingAnchor, constant: -14),
            detailScroll.topAnchor.constraint(equalTo: status.bottomAnchor, constant: 8),
            detailScroll.leadingAnchor.constraint(equalTo: root.leadingAnchor, constant: 14),
            detailScroll.trailingAnchor.constraint(equalTo: root.trailingAnchor, constant: -14),
            detailScroll.heightAnchor.constraint(equalToConstant: 120),
            detailText.widthAnchor.constraint(equalTo: detailScroll.widthAnchor, constant: -16),
            detailText.leadingAnchor.constraint(equalTo: detailScroll.leadingAnchor, constant: 8),
            detailText.topAnchor.constraint(equalTo: detailScroll.topAnchor, constant: 8),
            stack.topAnchor.constraint(equalTo: scroll.contentView.topAnchor),
            stack.leadingAnchor.constraint(equalTo: scroll.contentView.leadingAnchor),
            stack.widthAnchor.constraint(equalTo: scroll.contentView.widthAnchor, constant: -16)
        ])
    }

    required init?(coder decoder: NSCoder) { fatalError("not used") }

    @objc private func runSearch() {
        let query = field.stringValue.trimmingCharacters(in: .whitespaces)
        guard !query.isEmpty else { return }
        status.stringValue = "Searching..."
        data.search(query) { [weak self] result in
            DispatchQueue.main.async {
                guard let self = self else { return }
                switch result {
                case .failure(let error):
                    self.status.stringValue = "Search failed: \(error)"
                case .success(let items):
                    self.status.stringValue = "\(items.count) result(s)"
                    self.show(items)
                }
            }
        }
    }

    private func icon(for format: String?) -> String {
        switch format ?? "" {
        case "VIDEO_GAME": return "\u{1F3AE}"
        case "BK": return "\u{1F4D6}"
        case "DVD", "BLU_RAY": return "\u{1F4BF}"
        case "EBOOK": return "\u{1F4F1}"
        case "AUDIOBOOK_CD", "EAUDIOBOOK": return "\u{1F3A7}"
        case "MUSIC_CD": return "\u{1F4BF}"
        default: return "\u{1F4DA}"
        }
    }

    private func placeholder(icon: String) -> NSImage {
        let image = NSImage(size: NSSize(width: 44, height: 58))
        image.lockFocus()
        NSColor(calibratedWhite: 0.92, alpha: 1).setFill()
        NSBezierPath(roundedRect: NSRect(x: 0, y: 0, width: 44, height: 58), xRadius: 6, yRadius: 6).fill()
        let attrs: [NSAttributedString.Key: Any] = [.font: NSFont.systemFont(ofSize: 22)]
        let size = icon.size(withAttributes: attrs)
        icon.draw(at: NSPoint(x: (44 - size.width) / 2, y: (58 - size.height) / 2), withAttributes: attrs)
        image.unlockFocus()
        return image
    }

    private func show(_ items: [CatalogItem]) {
        stack.setHuggingPriority(.required, for: .vertical)
        for view in stack.arrangedSubviews { stack.removeArrangedSubview(view); view.removeFromSuperview() }
        holdItems = [:]
        let theme = Theme.named(Preferences.themeName)
        for (index, item) in items.enumerated() {
            let thumb = NSImageView()
            thumb.imageScaling = .scaleProportionallyUpOrDown
            thumb.translatesAutoresizingMaskIntoConstraints = false
            thumb.widthAnchor.constraint(equalToConstant: 44).isActive = true
            thumb.heightAnchor.constraint(equalToConstant: 58).isActive = true
            thumb.image = placeholder(icon: icon(for: item.format))
            if let urlString = item.jacketURL, let url = URL(string: urlString) {
                URLSession.shared.dataTask(with: url) { data, _, _ in
                    guard let data = data, let image = NSImage(data: data) else { return }
                    DispatchQueue.main.async { thumb.image = image }
                }.resume()
            }
            let title = NSTextField(labelWithString: "\(icon(for: item.format)) \(item.title)")
            title.font = NSFont.systemFont(ofSize: 13, weight: .medium)
            title.lineBreakMode = .byTruncatingTail
            let sub = [item.subtitle, item.author.map { "by \($0)" }, item.year]
                .compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: " · ")
            let detail = NSTextField(labelWithString:
                [sub, item.format ?? "", item.available ? "Available" : "Not available"]
                    .filter { !$0.isEmpty }.joined(separator: "\n"))
            detail.font = NSFont.systemFont(ofSize: 11)
            detail.textColor = .secondaryLabelColor
            detail.maximumNumberOfLines = 3
            let hold = NSButton(title: "Hold", target: self, action: #selector(placeHold(_:)))
            hold.identifier = NSUserInterfaceItemIdentifier(item.id)
            let text = NSStackView(views: [title, detail])
            text.orientation = .vertical
            text.alignment = .leading
            text.spacing = 1
            text.setContentHuggingPriority(.defaultLow, for: .horizontal)
            hold.setContentHuggingPriority(.required, for: .horizontal)
            let row = NSStackView(views: [thumb, text, hold])
            row.distribution = .fill
            row.orientation = .horizontal
            row.alignment = .centerY
            row.spacing = 10
            let card = NSView()
            card.wantsLayer = true
            card.layer?.backgroundColor = theme.primary.withAlphaComponent(index % 2 == 0 ? 0.07 : 0.13).cgColor
            card.layer?.borderColor = theme.cardBorder.cgColor
            card.layer?.borderWidth = 1
            card.layer?.cornerRadius = 12
            row.translatesAutoresizingMaskIntoConstraints = false
            card.addSubview(row)
            NSLayoutConstraint.activate([
                row.topAnchor.constraint(equalTo: card.topAnchor, constant: 8),
                row.bottomAnchor.constraint(equalTo: card.bottomAnchor, constant: -8),
                row.leadingAnchor.constraint(equalTo: card.leadingAnchor, constant: 10),
                row.trailingAnchor.constraint(equalTo: card.trailingAnchor, constant: -10)
            ])
            card.identifier = NSUserInterfaceItemIdentifier(item.id)
            let click = NSClickGestureRecognizer(target: self, action: #selector(selectCard(_:)))
            card.addGestureRecognizer(click)
            stack.addArrangedSubview(card)
            card.widthAnchor.constraint(equalTo: stack.widthAnchor).isActive = true
            card.heightAnchor.constraint(equalToConstant: 76).isActive = true
            holdItems[item.id] = item
        }
    }

    private var holdItems: [String: CatalogItem] = [:]

    @objc private func selectCard(_ sender: NSClickGestureRecognizer) {
        guard let id = sender.view?.identifier?.rawValue, let item = holdItems[id] else { return }
        detailText.stringValue = "\(item.title)\nLoading details..."
        data.detail(item) { [weak self] result in
            DispatchQueue.main.async {
                switch result {
                case .failure(let e): self?.detailText.stringValue = "\(item.title)\nDetails failed: \(e)"
                case .success(let d):
                    var lines = [item.title]
                    if let v = d.edition, !v.isEmpty { lines.append(v) }
                    if let v = d.publisher, !v.isEmpty { lines.append(v) }
                    if let v = d.copiesLine { lines.append(v) }
                    if let v = d.summary, !v.isEmpty { lines.append("\n" + v) }
                    if !d.branchLines.isEmpty { lines.append("\n" + d.branchLines.joined(separator: "\n")) }
                    self?.detailText.stringValue = lines.joined(separator: "\n")
                }
            }
        }
    }

    @objc private func placeHold(_ sender: NSButton) {
        guard let id = sender.identifier?.rawValue, let item = holdItems[id] else { return }
        status.stringValue = "Placing hold..."
        data.placeHold(item) { [weak self] message in
            self?.status.stringValue = message
        }
    }
}
