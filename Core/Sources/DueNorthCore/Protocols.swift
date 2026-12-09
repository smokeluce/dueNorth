import Foundation

/// Implemented per platform (macOS: Keychain).
public protocol CredentialStore {
    func load() -> Credentials?
    func save(_ credentials: Credentials) throws
    func clear() throws
}

/// Implemented per platform (macOS: NSUserNotification).
public protocol Notifier {
    func notify(title: String, body: String, at date: Date?)
}

/// The one place that knows about the library site. Everything above it is portable.
public protocol LibraryClient {
    func signIn(_ credentials: Credentials, completion: @escaping (Result<Void>) -> Void)
    func fetchLoans(completion: @escaping (Result<[Loan]>) -> Void)
    func fetchHolds(completion: @escaping (Result<[Hold]>) -> Void)
    func renew(_ loan: Loan, completion: @escaping (Result<Loan>) -> Void)
    func search(_ query: String, completion: @escaping (Result<[CatalogItem]>) -> Void)
    func placeHold(on item: CatalogItem, completion: @escaping (Result<Hold>) -> Void)
}
