import Foundation
import WebKit
import dueNorthCore

// MARK: - Reading the sign-in out of the web view

enum SessionGrabber {
    private static let pageURL = URL(string: "https://more.bibliocommons.com/v2/holds")!
    private static let userAgent = "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_13_6) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/12.0 Safari/605.1.15"

    private static let urlSession: URLSession = {
        let config = URLSessionConfiguration.ephemeral
        config.httpShouldSetCookies = false
        config.httpCookieAcceptPolicy = .never
        return URLSession(configuration: config)
    }()

    /// Uses the cookies the web view saved to load the holds page, then pulls the
    /// session (token, session id, account id) out of the JSON embedded in that page.
    static func grab(completion: @escaping (Result<Session>) -> Void) {
        WKWebsiteDataStore.default().httpCookieStore.getAllCookies { cookies in
            let pageCookies = cookieHeader(cookies, host: "more.bibliocommons.com")
            guard !pageCookies.isEmpty else {
                completion(.failure(ClientError.notSignedIn))
                return
            }
            let gatewayCookies = cookieHeader(cookies, host: "gateway.bibliocommons.com")

            var request = URLRequest(url: pageURL)
            request.setValue(pageCookies, forHTTPHeaderField: "Cookie")
            request.setValue(userAgent, forHTTPHeaderField: "User-Agent")
            request.setValue("text/html,application/xhtml+xml", forHTTPHeaderField: "Accept")
            request.timeoutInterval = 30

            urlSession.dataTask(with: request) { data, _, error in
                if let error = error {
                    completion(.failure(error))
                    return
                }
                guard let data = data, let html = String(data: data, encoding: .utf8) else {
                    completion(.failure(ClientError.badResponse))
                    return
                }
                do {
                    let session = try PageStateParser.session(
                        fromHTML: html,
                        cookieHeader: gatewayCookies.isEmpty ? nil : gatewayCookies)
                    completion(.success(session))
                } catch {
                    completion(.failure(error))
                }
            }.resume()
        }
    }

    /// Forgets the library sign-in (used by "Sign out").
    static func clearSavedLogin(completion: @escaping () -> Void) {
        let store = WKWebsiteDataStore.default()
        let types = WKWebsiteDataStore.allWebsiteDataTypes()
        store.fetchDataRecords(ofTypes: types) { records in
            let mine = records.filter { $0.displayName.contains("bibliocommons") }
            store.removeData(ofTypes: types, for: mine) { completion() }
        }
    }

    private static func cookieHeader(_ cookies: [HTTPCookie], host: String) -> String {
        let matching = cookies.filter { cookie in
            var domain = cookie.domain.lowercased()
            if domain.hasPrefix(".") { domain = String(domain.dropFirst()) }
            return host == domain || host.hasSuffix("." + domain)
        }
        return matching.map { "\($0.name)=\($0.value)" }.joined(separator: "; ")
    }
}

// MARK: - Live loans and holds

final class LiveData {
    static let didUpdate = Notification.Name("dueNorth.liveDataDidUpdate")

    private(set) var loans: [Loan] = []
    private(set) var holds: [Hold] = []
    private(set) var statusText = "Starting..."
    private(set) var isSignedIn = false

    /// Called when there is no usable sign-in and the person needs to log in.
    var onNeedsSignIn: (() -> Void)?

    private var client: BiblioCommonsClient?
    private var refreshing = false
    private var sessionStarted = Date.distantPast

    private static let timeFormatter: DateFormatter = {
        let f = DateFormatter()
        f.dateStyle = .none
        f.timeStyle = .short
        return f
    }()

    /// Try the sign-in the web view already has; ask for a new one if there is none.
    func start() {
        restoreSession()
    }

    /// Called by the sign-in window once the person has logged in.
    func adopt(_ session: Session) {
        sessionStarted = Date()
        client = BiblioCommonsClient(session: session)
        isSignedIn = true
        refresh()
    }

    func renew(_ loan: Loan) {
        guard let client = client else { return }
        statusText = "Renewing..."
        post()
        client.renew([loan]) { [weak self] result in
            DispatchQueue.main.async {
                switch result {
                case .success(let outcome):
                    self?.statusText = outcome.friendlyFailures.first ?? "Renewed"
                case .failure(let error):
                    self?.statusText = "Couldn't renew: " + (self?.describe(error) ?? "")
                }
                self?.post()
                if case .success(let outcome) = result, outcome.isSuccess { self?.refresh() }
            }
        }
    }

    func cancel(_ hold: Hold) {
        guard let client = client else { return }
        statusText = "Cancelling hold..."
        post()
        client.cancel([hold]) { [weak self] result in
            DispatchQueue.main.async {
                switch result {
                case .success(let outcome):
                    self?.statusText = outcome.friendlyFailures.first ?? "Hold cancelled"
                case .failure(let error):
                    self?.statusText = "Couldn't cancel: " + (self?.describe(error) ?? "")
                }
                self?.post()
                if case .success(let outcome) = result, outcome.isSuccess { self?.refresh() }
            }
        }
    }

    func search(_ query: String, completion: @escaping (Result<[CatalogItem]>) -> Void) {
        guard let client = client else { completion(.failure(ClientError.notSignedIn)); return }
        client.search(query, completion: completion)
    }

    func detail(_ item: CatalogItem, completion: @escaping (Result<ItemDetail>) -> Void) {
        guard let client = client else { completion(.failure(ClientError.notSignedIn)); return }
        client.detail(item, completion: completion)
    }

    func placeHold(_ item: CatalogItem, completion: @escaping (String) -> Void) {
        guard let client = client else { completion("Not signed in"); return }
        client.placeHold(item) { [weak self] result in
            DispatchQueue.main.async {
                switch result {
                case .success(let outcome):
                    completion(outcome.friendlyFailures.first ?? "Hold placed")
                    if outcome.isSuccess { self?.refresh() }
                case .failure(let error):
                    completion("Couldn't place hold: " + (self?.describe(error) ?? ""))
                }
            }
        }
    }

    func signOut() {
        client = nil
        isSignedIn = false
        loans = []
        holds = []
        statusText = "Signed out"
        post()
        SessionGrabber.clearSavedLogin { [weak self] in self?.post() }
    }

    func refresh() {
        guard let client = client else {
            restoreSession()
            return
        }
        guard !refreshing else { return }
        refreshing = true
        statusText = "Refreshing..."
        post()

        let group = DispatchGroup()
        var newLoans: [Loan]?
        var newHolds: [Hold]?
        var failure: Error?

        group.enter()
        client.fetchLoans { result in
            DispatchQueue.main.async {
                switch result {
                case .success(let value): newLoans = value
                case .failure(let error): failure = error
                }
                group.leave()
            }
        }

        group.enter()
        client.fetchHolds { result in
            DispatchQueue.main.async {
                switch result {
                case .success(let value): newHolds = value
                case .failure(let error): failure = error
                }
                group.leave()
            }
        }

        group.notify(queue: .main) { [weak self] in
            self?.finishRefresh(loans: newLoans, holds: newHolds, failure: failure)
        }
    }

    // MARK: private

    private func finishRefresh(loans newLoans: [Loan]?, holds newHolds: [Hold]?, failure: Error?) {
        refreshing = false

        if let error = failure {
            if case ClientError.notSignedIn = error {
                NSLog("dueNorth session expired, age %.0f min", Date().timeIntervalSince(sessionStarted)/60)
                client = nil
                isSignedIn = false
                if Date().timeIntervalSince(sessionStarted) < 20 {
                    // We just signed in and the library still said no: don't loop.
                    statusText = "The library rejected the sign-in. Use Sign out, then sign in again."
                    post()
                } else {
                    restoreSession()
                }
                return
            }
            NSLog("dueNorth refresh failed, session age %.0f min: %@", Date().timeIntervalSince(sessionStarted)/60, describe(error))
            statusText = "Couldn't refresh: " + describe(error)
            post()
            return
        }

        loans = newLoans ?? []
        holds = newHolds ?? []
        statusText = "Updated " + LiveData.timeFormatter.string(from: Date())
        NSLog("dueNorth refresh ok, session age %.0f min", Date().timeIntervalSince(sessionStarted)/60)
        post()
    }

    private func restoreSession() {
        statusText = "Checking for a saved sign-in..."
        post()
        SessionGrabber.grab { [weak self] result in
            DispatchQueue.main.async {
                guard let strongSelf = self else { return }
                switch result {
                case .success(let session):
                    strongSelf.sessionStarted = Date()
                    strongSelf.client = BiblioCommonsClient(session: session)
                    strongSelf.isSignedIn = true
                    strongSelf.refresh()
                case .failure:
                    strongSelf.isSignedIn = false
                    strongSelf.statusText = "Not signed in"
                    strongSelf.post()
                    strongSelf.onNeedsSignIn?()
                }
            }
        }
    }

    private func describe(_ error: Error) -> String {
        if let clientError = error as? ClientError { return clientError.message }
        return error.localizedDescription
    }

    private func post() {
        DispatchQueue.main.async {
            NotificationCenter.default.post(name: LiveData.didUpdate, object: nil)
        }
    }
}
