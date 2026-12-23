import Foundation

public struct Loan: Equatable {
    public let id: String
    public let title: String
    public let author: String?
    public let dueDate: Date
    public let renewable: Bool
    public let metadataId: String
    public let timesRenewed: Int
    public init(id: String, title: String, author: String?, dueDate: Date, renewable: Bool,
                metadataId: String = "", timesRenewed: Int = 0) {
        self.id = id; self.title = title; self.author = author
        self.dueDate = dueDate; self.renewable = renewable
        self.metadataId = metadataId; self.timesRenewed = timesRenewed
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
    public let metadataId: String
    public let canCancel: Bool
    public init(id: String, title: String, status: HoldStatus,
                metadataId: String = "", canCancel: Bool = true) {
        self.id = id; self.title = title; self.status = status
        self.metadataId = metadataId; self.canCancel = canCancel
    }
}

public struct CatalogItem: Equatable {
    public let id: String
    public let title: String
    public let author: String?
    public let format: String?
    public let available: Bool
    public let subtitle: String?
    public let year: String?
    public let jacketURL: String?
    public init(id: String, title: String, author: String?, format: String?, available: Bool,
                subtitle: String? = nil, year: String? = nil, jacketURL: String? = nil) {
        self.id = id; self.title = title; self.author = author
        self.format = format; self.available = available
        self.subtitle = subtitle; self.year = year; self.jacketURL = jacketURL
    }
}

public struct Credentials: Equatable {
    public let identifier: String
    public let pin: String
    public init(identifier: String, pin: String) {
        self.identifier = identifier; self.pin = pin
    }
}

// Swift 4.2 has no stdlib Result type.
public enum Result<T> {
    case success(T)
    case failure(Error)
    public func get() throws -> T {
        switch self { case .success(let v): return v; case .failure(let e): throw e }
    }
}

public struct ItemDetail: Equatable {
    public let summary: String?
    public let edition: String?
    public let publisher: String?
    public let copiesLine: String?
    public let branchLines: [String]
    public init(summary: String?, edition: String?, publisher: String?, copiesLine: String?, branchLines: [String]) {
        self.summary = summary; self.edition = edition; self.publisher = publisher
        self.copiesLine = copiesLine; self.branchLines = branchLines
    }
}
