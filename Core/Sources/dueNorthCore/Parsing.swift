import Foundation

public enum ParseError: Error {
    case notJSON
    case badField(String)
}

/// What the site said about a renew / cancel / place-hold call.
/// HTTP 200 does not mean it worked: check `failures`.
public struct ActionOutcome: Equatable {
    public let successCount: Int
    public let failures: [String]
    public var isSuccess: Bool { return failures.isEmpty }
}

public enum BiblioCommonsParser {

    // MARK: checkouts

    public static func loans(from data: Data) throws -> [Loan] {
        let root = try object(data)
        let entities = root["entities"] as? [String: Any] ?? [:]
        let checkouts = entities["checkouts"] as? [String: Any] ?? [:]
        let bibs = entities["bibs"] as? [String: Any] ?? [:]

        var result: [Loan] = []
        for (key, value) in checkouts {
            guard let c = value as? [String: Any] else { continue }
            let id = c["checkoutId"] as? String ?? key
            let metadataId = c["metadataId"] as? String ?? ""
            let brief = ((bibs[metadataId] as? [String: Any])?["briefInfo"]) as? [String: Any]

            let rawTitle = c["bibTitle"] as? String ?? brief?["title"] as? String ?? "Untitled"
            guard let dueString = c["dueDate"] as? String, let due = parseDay(dueString) else {
                throw ParseError.badField("dueDate")
            }
            let actions = c["actions"] as? [String] ?? []
            result.append(Loan(id: id,
                               title: cleanTitle(rawTitle),
                               author: firstAuthor(brief?["authors"]),
                               dueDate: due,
                               renewable: actions.contains("renew"),
                               metadataId: metadataId,
                               timesRenewed: c["timesRenewed"] as? Int ?? 0))
        }
        return result.sorted { $0.dueDate < $1.dueDate }
    }

    // MARK: holds

    public static func holds(from data: Data) throws -> [Hold] {
        let root = try object(data)
        let entities = root["entities"] as? [String: Any] ?? [:]
        let holds = entities["holds"] as? [String: Any] ?? [:]

        var result: [Hold] = []
        for (key, value) in holds {
            guard let h = value as? [String: Any] else { continue }
            let id = h["holdsId"] as? String ?? key
            let rawStatus = h["status"] as? String ?? ""
            let position = h["holdsPosition"] as? Int ?? -1

            let status: HoldStatus
            if rawStatus == "READY_FOR_PICKUP" {
                status = .readyForPickup(until: (h["pickupByDate"] as? String).flatMap(parseDay))
            } else if position > 0 {
                status = .waiting(position: position)
            } else {
                status = .other(prettify(rawStatus))
            }
            let actions = h["actions"] as? [String] ?? []
            result.append(Hold(id: id,
                               title: cleanTitle(h["bibTitle"] as? String ?? "Untitled"),
                               status: status,
                               metadataId: h["metadataId"] as? String ?? "",
                               canCancel: actions.contains("cancel")))
        }
        return result.sorted { a, b in
            let ar = isReady(a.status), br = isReady(b.status)
            if ar != br { return ar }
            return a.title < b.title
        }
    }

    public static func searchResults(from data: Data) throws -> [CatalogItem] {
        guard let obj = try JSONSerialization.jsonObject(with: data) as? [String: Any],
              let entities = obj["entities"] as? [String: Any],
              let bibs = entities["bibs"] as? [String: Any] else { throw ClientError.badResponse }
        let order = ((obj["catalogSearch"] as? [String: Any])?["results"] as? [[String: Any]])?
            .compactMap { $0["representative"] as? String } ?? Array(bibs.keys)
        return order.compactMap { id in
            guard let bib = bibs[id] as? [String: Any],
                  let info = bib["briefInfo"] as? [String: Any],
                  let title = info["title"] as? String else { return nil }
            let avail = bib["availability"] as? [String: Any]
            let authors = info["authors"] as? [String]
            let jacket = info["jacket"] as? [String: Any]
            return CatalogItem(id: id, title: title, author: authors?.first,
                               format: info["format"] as? String,
                               available: (avail?["availableCopies"] as? Int ?? 0) > 0,
                               subtitle: info["subtitle"] as? String,
                               year: info["publicationDate"] as? String,
                               jacketURL: (jacket?["medium"] as? String) ?? (jacket?["small"] as? String))
        }
    }

    // MARK: renew / cancel / place hold responses

    public static func outcome(from data: Data) throws -> ActionOutcome {
        let root = try object(data)
        let failureList = root["failures"] as? [[String: Any]] ?? []
        let messages: [String] = failureList.map { f in
            let dto = f["errorResponseDTO"] as? [String: Any]
            return dto?["message"] as? String ?? "The library refused the request."
        }
        return ActionOutcome(successCount: root["successCount"] as? Int ?? 0, failures: messages)
    }

    // MARK: helpers (internal so tests can reach them)

    static func object(_ data: Data) throws -> [String: Any] {
        guard let json = try? JSONSerialization.jsonObject(with: data),
              let dict = json as? [String: Any] else { throw ParseError.notJSON }
        return dict
    }

    static let dayFormatter: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.timeZone = TimeZone.current
        f.dateFormat = "yyyy-MM-dd"
        return f
    }()

    static func parseDay(_ s: String) -> Date? {
        return dayFormatter.date(from: s)
    }

    static func cleanTitle(_ raw: String) -> String {
        var t = raw
        if let r = t.range(of: " / ") { t = String(t[t.startIndex..<r.lowerBound]) }
        let junk = CharacterSet(charactersIn: " .,;:/").union(.whitespacesAndNewlines)
        let trimmed = t.trimmingCharacters(in: junk)
        return trimmed.isEmpty ? raw : trimmed
    }

    static func firstAuthor(_ any: Any?) -> String? {
        if let names = any as? [String] { return names.first }
        if let objs = any as? [[String: Any]] { return objs.first?["name"] as? String }
        return nil
    }

    static func prettify(_ s: String) -> String {
        if s.isEmpty { return "Unknown" }
        let words = s.lowercased().replacingOccurrences(of: "_", with: " ")
        return String(words.prefix(1)).uppercased() + String(words.dropFirst())
    }

    static func isReady(_ s: HoldStatus) -> Bool {
        if case .readyForPickup = s { return true }
        return false
    }
}

extension BiblioCommonsParser {
    public static func detail(discovery: Data, availability: Data, itemId: String) -> ItemDetail {
        var summary: String?, edition: String?, publisher: String?
        if let obj = try? JSONSerialization.jsonObject(with: discovery),
           let root = obj as? [String: Any],
           let entities = root["entities"] as? [String: Any],
           let bibs = entities["catalogBibs"] as? [String: Any] {
            // discovery may key related bibs; prefer exact id, else first with brief
            let bib = (bibs[itemId] as? [String: Any]) ?? (bibs.values.first as? [String: Any])
            if let brief = bib?["brief"] as? [String: Any] {
                summary = brief["description"] as? String
                edition = brief["edition"] as? String
            }
            if let fields = bib?["fields"] as? [[String: Any]] {
                for cat in fields {
                    for it in (cat["items"] as? [[String: Any]] ?? []) where (it["fieldName"] as? String) == "PUBLICATION" {
                        if let vals = ((it["fieldValues"] as? [[String: Any]])?.first?["primary"] as? [String: Any])?["values"] as? [String] {
                            publisher = vals.first
                        }
                    }
                }
            }
        }
        var copies: String?, branches: [String] = []
        if let obj = try? JSONSerialization.jsonObject(with: availability),
           let root = obj as? [String: Any],
           let entities = root["entities"] as? [String: Any] {
            if let avails = entities["availabilities"] as? [String: Any],
               let a = avails[itemId] as? [String: Any] {
                copies = "\(a["availableCopies"] ?? 0) of \(a["totalCopies"] ?? 0) copies available"
                    + ((a["heldCopies"] as? Int ?? 0) > 0 ? ", \(a["heldCopies"]!) held" : "")
            }
            if let items = entities["bibItems"] as? [String: Any] {
                for (_, v) in items {
                    guard let it = v as? [String: Any] else { continue }
                    let branch = it["branchName"] as? String ?? ""
                    let coll = it["collection"] as? String ?? ""
                    let call = it["callNumber"] as? String ?? ""
                    let st = (it["availability"] as? [String: Any])?["status"] as? String ?? ""
                    branches.append([branch, coll, call, st].filter { !$0.isEmpty }.joined(separator: " · "))
                }
            }
        }
        return ItemDetail(summary: summary, edition: edition, publisher: publisher,
                          copiesLine: copies, branchLines: branches.sorted())
    }
}
