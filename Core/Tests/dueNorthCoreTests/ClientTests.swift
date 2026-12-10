import XCTest
@testable import dueNorthCore

final class FakeTransport: HTTPTransport {
    var lastRequest: HTTPRequest?
    var status = 200
    var responseBody = Data()
    func send(_ request: HTTPRequest, completion: @escaping (Result<HTTPResponse>) -> Void) {
        lastRequest = request
        completion(.success(HTTPResponse(status: status, data: responseBody)))
    }
}

func successValue<T>(_ r: Result<T>) -> T? {
    if case .success(let v) = r { return v }
    return nil
}

final class ClientTests: XCTestCase {
    let session = Session(accessToken: "tok", sessionId: "sid", accountId: 42)

    func testSessionFromPage() throws {
        let html = """
        <html><head></head><body>
        <script type="application/json" data-iso-key="_0">{"auth":{"authToken":"tok","sessionId":"sid-1"},"entities":{"accounts":{"42":{"id":42,"barcode":"x"}}}}</script>
        </body></html>
        """
        let s = try PageStateParser.session(fromHTML: html)
        XCTAssertEqual(s.accessToken, "tok")
        XCTAssertEqual(s.sessionId, "sid-1")
        XCTAssertEqual(s.accountId, 42)
    }

    func testSessionWhenSignedOut() {
        let html = "<script type=\"application/json\" data-iso-key=\"_0\">{\"auth\":{},\"entities\":{}}</script>"
        XCTAssertThrowsError(try PageStateParser.session(fromHTML: html))
    }

    func testFetchLoansRequest() {
        let t = FakeTransport()
        t.responseBody = Data("""
        {"entities":{"checkouts":{"c1":{"checkoutId":"c1","metadataId":"S1","bibTitle":"A",
         "dueDate":"2026-12-18","actions":["renew"]}}}}
        """.utf8)
        let client = BiblioCommonsClient(session: session, transport: t)
        var loans: [Loan]?
        client.fetchLoans { loans = successValue($0) }
        XCTAssertEqual(loans?.count, 1)
        let url = t.lastRequest!.url.absoluteString
        XCTAssertTrue(url.contains("/v2/libraries/more/checkouts?"))
        XCTAssertTrue(url.contains("accountId=42"))
        XCTAssertTrue(url.contains("status=OUT"))
        XCTAssertEqual(t.lastRequest!.headers["x-access-token"], "tok")
        XCTAssertEqual(t.lastRequest!.headers["x-session-id"], "sid")
        XCTAssertEqual(t.lastRequest!.method, "GET")
    }

    func testRenewBody() throws {
        let t = FakeTransport()
        t.responseBody = Data("{}".utf8)
        let client = BiblioCommonsClient(session: session, transport: t)
        let loan = Loan(id: "c1", title: "A", author: nil, dueDate: Date(), renewable: true)
        var outcome: ActionOutcome?
        client.renew([loan]) { outcome = successValue($0) }
        XCTAssertEqual(outcome?.isSuccess, true)
        XCTAssertEqual(t.lastRequest!.method, "PATCH")
        let body = try JSONSerialization.jsonObject(with: t.lastRequest!.body!) as! [String: Any]
        XCTAssertEqual(body["accountId"] as? Int, 42)
        XCTAssertEqual(body["checkoutIds"] as? [String], ["c1"])
        XCTAssertEqual(body["renew"] as? Bool, true)
    }

    func testCancelReportsFailure() throws {
        let t = FakeTransport()
        t.responseBody = Data("""
        {"failures":[{"id":"h1","errorResponseDTO":{"message":"Unable to modify hold, it is not yet available."}}]}
        """.utf8)
        let client = BiblioCommonsClient(session: session, transport: t)
        let hold = Hold(id: "h1", title: "A", status: .other("x"), metadataId: "S9")
        var outcome: ActionOutcome?
        client.cancel([hold]) { outcome = successValue($0) }
        XCTAssertEqual(outcome?.isSuccess, false)
        XCTAssertEqual(t.lastRequest!.method, "DELETE")
        let body = try JSONSerialization.jsonObject(with: t.lastRequest!.body!) as! [String: Any]
        XCTAssertEqual(body["holdIds"] as? [String], ["h1"])
        XCTAssertEqual(body["metadataIds"] as? [String], ["S9"])
    }

    func testExpiredSession() {
        let t = FakeTransport()
        t.status = 401
        let client = BiblioCommonsClient(session: session, transport: t)
        var failed = false
        client.fetchHolds { r in
            if case .failure(let e) = r, case ClientError.notSignedIn = e { failed = true }
        }
        XCTAssertTrue(failed)
    }
}
