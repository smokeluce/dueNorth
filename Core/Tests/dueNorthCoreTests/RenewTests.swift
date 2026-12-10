import XCTest
@testable import dueNorthCore

final class RenewTests: XCTestCase {
    func testRenewRefusedBecauseOnHold() throws {
        let json = """
        {"borrowing":{"checkouts":{"items":[]}},"entities":{"checkouts":{}},
         "failures":[{"providerType":"ILS","id":"111111","itemId":null,"metadataId":null,
         "errorResponseDTO":{"fieldErrors":{},"message":"ON HOLD","classification":"RenewFailed"}}]}
        """
        let o = try BiblioCommonsParser.outcome(from: Data(json.utf8))
        XCTAssertFalse(o.isSuccess)
        XCTAssertEqual(o.failures, ["ON HOLD"])
        XCTAssertEqual(o.friendlyFailures, ["Someone else has this on hold, so it can't be renewed."])
    }
}
