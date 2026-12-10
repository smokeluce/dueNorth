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
/// Completions may arrive on a background thread.
public protocol LibraryClient {
    func fetchLoans(completion: @escaping (Result<[Loan]>) -> Void)
    func fetchHolds(completion: @escaping (Result<[Hold]>) -> Void)
    func renew(_ loans: [Loan], completion: @escaping (Result<ActionOutcome>) -> Void)
    func cancel(_ holds: [Hold], completion: @escaping (Result<ActionOutcome>) -> Void)
}
