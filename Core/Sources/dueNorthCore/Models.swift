import Foundation

public struct Loan: Equatable {
    public let id: String
    public let title: String
    public let author: String?
    public let dueDate: Date
    public let renewable: Bool
    public init(id: String, title: String, author: String?, dueDate: Date, renewable: Bool) {
        self.id = id; self.title = title; self.author = author
        self.dueDate = dueDate; self.renewable = renewable
    }
}

public enum HoldStatus: Equatable {
    case waiting(position: Int)
    case readyForPickup(until: Date?)
    case other(String)
}

public struct Hold: Equatable {
    public let id: String
    public let title: String
    public let status: HoldStatus
    public init(id: String, title: String, status: HoldStatus) {
        self.id = id; self.title = title; self.status = status
    }
}

public struct CatalogItem: Equatable {
    public let id: String
    public let title: String
    public let author: String?
    public let format: String?
    public let available: Bool
    public init(id: String, title: String, author: String?, format: String?, available: Bool) {
        self.id = id; self.title = title; self.author = author
        self.format = format; self.available = available
    }
}

public struct Credentials: Equatable {
    public let cardNumber: String
    public let pin: String
    public init(cardNumber: String, pin: String) {
        self.cardNumber = cardNumber; self.pin = pin
    }
}

// Swift 4.2 has no stdlib Result type.
public enum Result<T> {
    case success(T)
    case failure(Error)
}
