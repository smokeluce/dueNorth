import XCTest
@testable import dueNorthCore

final class ParsingTests: XCTestCase {

    func testLoans() throws {
        let json = """
        {"entities":{
          "checkouts":{
            "c1":{"checkoutId":"c1","metadataId":"S1","bibTitle":"Test game / [developed by] Someone.",
                  "dueDate":"2026-12-18","timesRenewed":1,"status":"OUT","actions":["renew","updateFormat"]},
            "c2":{"checkoutId":"c2","metadataId":"S2","bibTitle":"Another one",
                  "dueDate":"2026-12-16","timesRenewed":2,"status":"OUT","actions":["updateFormat"]}},
          "bibs":{"S1":{"briefInfo":{"title":"Test game","authors":["Someone"]}}}}}
        """
        let loans = try BiblioCommonsParser.loans(from: Data(json.utf8))
        XCTAssertEqual(loans.count, 2)
        XCTAssertEqual(loans[0].id, "c2")                 // sorted by due date
        XCTAssertFalse(loans[0].renewable)
        XCTAssertEqual(loans[1].title, "Test game")       // credit text stripped
        XCTAssertEqual(loans[1].author, "Someone")
        XCTAssertTrue(loans[1].renewable)
        XCTAssertEqual(loans[1].timesRenewed, 1)
        let c = Calendar.current.dateComponents([.year, .month, .day], from: loans[1].dueDate)
        XCTAssertEqual(c.year, 2026); XCTAssertEqual(c.month, 12); XCTAssertEqual(c.day, 18)
    }

    func testHolds() throws {
        let json = """
        {"entities":{"holds":{
          "h1":{"holdsId":"h1","metadataId":"S1","bibTitle":"Ready game / [by] X.","status":"READY_FOR_PICKUP",
                "holdsPosition":-1,"pickupByDate":"2026-12-16","actions":["cancel"]},
          "h2":{"holdsId":"h2","metadataId":"S2","bibTitle":"Waiting book","status":"IN_QUEUE",
                "holdsPosition":3,"actions":["cancel","suspend"]},
          "h3":{"holdsId":"h3","metadataId":"S3","bibTitle":"Future game.","status":"NOT_YET_AVAILABLE",
                "holdsPosition":-1,"actions":["cancel","suspend","updateLocation"]}}}}
        """
        let holds = try BiblioCommonsParser.holds(from: Data(json.utf8))
        XCTAssertEqual(holds.count, 3)
        XCTAssertEqual(holds[0].id, "h1")                 // ready sorts first
        XCTAssertEqual(holds[0].title, "Ready game")
        if case .readyForPickup(let d) = holds[0].status { XCTAssertNotNil(d) } else { XCTFail() }
        let waiting = holds.first { $0.id == "h2" }!
        XCTAssertEqual(waiting.status, .waiting(position: 3))
        let future = holds.first { $0.id == "h3" }!
        XCTAssertEqual(future.status, .other("Not yet available"))
        XCTAssertTrue(future.canCancel)
    }

    func testOutcomeFailure() throws {
        let json = """
        {"failures":[{"id":"h3","errorResponseDTO":{"message":"Unable to modify hold, it is not yet available."}}]}
        """
        let o = try BiblioCommonsParser.outcome(from: Data(json.utf8))
        XCTAssertFalse(o.isSuccess)
        XCTAssertEqual(o.failures, ["Unable to modify hold, it is not yet available."])
    }

    func testOutcomeSuccess() throws {
        let o = try BiblioCommonsParser.outcome(from: Data("{\"successCount\":1}".utf8))
        XCTAssertTrue(o.isSuccess)
        XCTAssertEqual(o.successCount, 1)
    }

    func testNotJSON() {
        XCTAssertThrowsError(try BiblioCommonsParser.loans(from: Data("nope".utf8)))
    }
}
