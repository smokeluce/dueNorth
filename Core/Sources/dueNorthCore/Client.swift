import Foundation

public enum ClientError: Error {
    case notSignedIn
    case http(Int)
    case badResponse

    public var message: String {
        switch self {
        case .notSignedIn: return "Signed out. Please sign in again."
        case .http(let code): return "The library site answered with error \(code)."
        case .badResponse: return "Unexpected response from the library site."
        }
    }
}

/// What the gateway needs to know about you. Held in memory only.
public struct Session: Equatable {
    public let accessToken: String
    public let sessionId: String
    public let accountId: Int
    public let cookieHeader: String?
    public init(accessToken: String, sessionId: String, accountId: Int, cookieHeader: String? = nil) {
        self.accessToken = accessToken; self.sessionId = sessionId
        self.accountId = accountId; self.cookieHeader = cookieHeader
    }
}

public enum PageStateParser {
    /// Pulls the session out of a logged-in BiblioCommons page (the JSON in the
    /// <script type="application/json" data-iso-key="_0"> tag).
    public static func session(fromHTML html: String, cookieHeader: String? = nil) throws -> Session {
        guard let json = embeddedJSON(in: html) else { throw ClientError.badResponse }
        let auth = json["auth"] as? [String: Any]
        guard let token = auth?["authToken"] as? String, !token.isEmpty,
              let sid = auth?["sessionId"] as? String, !sid.isEmpty else {
            throw ClientError.notSignedIn
        }
        let entities = json["entities"] as? [String: Any] ?? [:]
        let accounts = entities["accounts"] as? [String: Any] ?? [:]
        var accountId: Int?
        for (key, value) in accounts {
            if let account = value as? [String: Any], let id = account["id"] as? Int {
                accountId = id; break
            }
            if let id = Int(key) { accountId = id; break }
        }
        guard let account = accountId else { throw ClientError.notSignedIn }
        return Session(accessToken: token, sessionId: sid, accountId: account, cookieHeader: cookieHeader)
    }

    static func embeddedJSON(in html: String) -> [String: Any]? {
        let ns = html as NSString
        let pattern = "<script[^>]*data-iso-key=\"_0\"[^>]*>"
        guard let re = try? NSRegularExpression(pattern: pattern, options: []),
              let m = re.firstMatch(in: html, options: [], range: NSRange(location: 0, length: ns.length))
        else { return nil }
        let start = m.range.location + m.range.length
        let rest = NSRange(location: start, length: ns.length - start)
        let end = ns.range(of: "</script>", options: [], range: rest)
        guard end.location != NSNotFound else { return nil }
        let text = ns.substring(with: NSRange(location: start, length: end.location - start))
        guard let obj = try? JSONSerialization.jsonObject(with: Data(text.utf8)) else { return nil }
        return obj as? [String: Any]
    }
}

// MARK: transport (swappable per platform, and in tests)

public struct HTTPRequest {
    public let url: URL
    public let method: String
    public let headers: [String: String]
    public let body: Data?
}

public struct HTTPResponse {
    public let status: Int
    public let data: Data
    public init(status: Int, data: Data) { self.status = status; self.data = data }
}

public protocol HTTPTransport {
    func send(_ request: HTTPRequest, completion: @escaping (Result<HTTPResponse>) -> Void)
}

public final class URLSessionTransport: HTTPTransport {
    private let session: URLSession
    public init(session: URLSession = URLSession(configuration: .ephemeral)) { self.session = session }

    public func send(_ request: HTTPRequest, completion: @escaping (Result<HTTPResponse>) -> Void) {
        var r = URLRequest(url: request.url)
        r.httpMethod = request.method
        r.httpBody = request.body
        r.timeoutInterval = 30
        for (k, v) in request.headers { r.setValue(v, forHTTPHeaderField: k) }
        session.dataTask(with: r) { data, response, error in
            if let error = error { completion(.failure(error)); return }
            guard let http = response as? HTTPURLResponse else {
                completion(.failure(ClientError.badResponse)); return
            }
            completion(.success(HTTPResponse(status: http.statusCode, data: data ?? Data())))
        }.resume()
    }
}

// MARK: the client

public final class BiblioCommonsClient: LibraryClient {
    private let transport: HTTPTransport
    private let library: String
    public var session: Session

    public init(session: Session, library: String = "more",
                transport: HTTPTransport = URLSessionTransport()) {
        self.session = session; self.library = library; self.transport = transport
    }

    public func fetchLoans(completion: @escaping (Result<[Loan]>) -> Void) {
        let req = makeRequest(method: "GET", path: "checkouts", query: [
            ("accountId", String(session.accountId)), ("size", "25"), ("status", "OUT"),
            ("page", "1"), ("sort", "status"), ("materialType", "")], body: nil)
        perform(req) { completion(BiblioCommonsClient.decode($0, BiblioCommonsParser.loans)) }
    }

    public func fetchHolds(completion: @escaping (Result<[Hold]>) -> Void) {
        let req = makeRequest(method: "GET", path: "holds", query: [
            ("accountId", String(session.accountId)), ("size", "25"), ("status", ""),
            ("page", "1"), ("sort", ""), ("materialType", "")], body: nil)
        perform(req) { completion(BiblioCommonsClient.decode($0, BiblioCommonsParser.holds)) }
    }

    public func renew(_ loans: [Loan], completion: @escaping (Result<ActionOutcome>) -> Void) {
        let body: [String: Any] = ["accountId": session.accountId,
                                   "checkoutIds": loans.map { $0.id }, "renew": true]
        let req = makeRequest(method: "PATCH", path: "checkouts", query: [], body: body)
        let count = loans.count
        perform(req) { result in
            // The renew response body was never captured, so be forgiving: if it is not
            // the usual JSON, a 2xx answer counts as success.
            completion(BiblioCommonsClient.decode(result) { data in
                if let outcome = try? BiblioCommonsParser.outcome(from: data) { return outcome }
                return ActionOutcome(successCount: count, failures: [])
            })
        }
    }

    public func cancel(_ holds: [Hold], completion: @escaping (Result<ActionOutcome>) -> Void) {
        let body: [String: Any] = ["accountId": session.accountId,
                                   "holdIds": holds.map { $0.id },
                                   "metadataIds": holds.map { $0.metadataId }]
        let req = makeRequest(method: "DELETE", path: "holds", query: [], body: body)
        perform(req) { completion(BiblioCommonsClient.decode($0, BiblioCommonsParser.outcome)) }
    }

    public func search(_ query: String, completion: @escaping (Result<[CatalogItem]>) -> Void) {
        let body: [String: Any] = ["query": query, "searchType": "smart", "view": "grouped"]
        let req = makeRequest(method: "POST", path: "bibs/search", query: [], body: body)
        perform(req) { completion(BiblioCommonsClient.decode($0, BiblioCommonsParser.searchResults)) }
    }

    public func placeHold(_ item: CatalogItem, branchId: String = "EC",
                          completion: @escaping (Result<ActionOutcome>) -> Void) {
        let body: [String: Any] = ["metadataId": item.id, "materialType": "PHYSICAL",
                                   "accountId": session.accountId, "enableSingleClickHolds": false,
                                   "materialParams": ["branchId": branchId, "expiryDate": NSNull(),
                                                      "errorMessageLocale": "en-US"]]
        let req = makeRequest(method: "POST", path: "holds", query: [], body: body)
        perform(req) { completion(BiblioCommonsClient.decode($0, BiblioCommonsParser.outcome)) }
    }

    public func detail(_ item: CatalogItem, completion: @escaping (Result<ItemDetail>) -> Void) {
        let disc = makeRequest(method: "GET", path: "bibs/\(item.id)/discovery", query: [], body: nil)
        perform(disc) { [weak self] r1 in
            guard let self = self else { return }
            let avail = self.makeRequest(method: "GET", path: "bibs/\(item.id)/availability", query: [], body: nil)
            self.perform(avail) { r2 in
                completion(BiblioCommonsClient.decode(r1) { d1 in
                    let d2 = (try? r2.get()) ?? Data()
                    return BiblioCommonsParser.detail(discovery: d1, availability: d2, itemId: item.id)
                })
            }
        }
    }

    // MARK: plumbing

    func makeRequest(method: String, path: String, query: [(String, String)],
                     body: [String: Any]?) -> HTTPRequest {
        var comps = URLComponents(string: "https://gateway.bibliocommons.com/v2/libraries/\(library)/\(path)")!
        comps.queryItems = query.map { URLQueryItem(name: $0.0, value: $0.1) }
            + [URLQueryItem(name: "locale", value: "en-US")]
        var headers = ["accept": "application/json",
                       "x-access-token": session.accessToken,
                       "x-session-id": session.sessionId]
        if let cookie = session.cookieHeader { headers["cookie"] = cookie }
        var data: Data?
        if let body = body {
            headers["content-type"] = "application/json"
            data = try? JSONSerialization.data(withJSONObject: body)
        }
        return HTTPRequest(url: comps.url!, method: method, headers: headers, body: data)
    }

    private func perform(_ request: HTTPRequest, completion: @escaping (Result<Data>) -> Void) {
        transport.send(request) { result in
            switch result {
            case .failure(let error):
                completion(.failure(error))
            case .success(let response):
                if response.status == 401 || response.status == 403 {
                    completion(.failure(ClientError.notSignedIn))
                } else if !(200..<300).contains(response.status) {
                    completion(.failure(ClientError.http(response.status)))
                } else {
                    completion(.success(response.data))
                }
            }
        }
    }

    static func decode<T>(_ result: Result<Data>, _ parse: (Data) throws -> T) -> Result<T> {
        switch result {
        case .failure(let error): return .failure(error)
        case .success(let data):
            do { return .success(try parse(data)) } catch { return .failure(error) }
        }
    }
}
