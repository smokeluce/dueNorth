import XCTest
@testable import dueNorthCore

final class DueDatesTests: XCTestCase {
    func testUrgencyBuckets() {
        let cal = Calendar.current
        let now = Date()
        func loan(daysFromNow d: Int) -> Loan {
            return Loan(id: "1", title: "T", author: nil,
                        dueDate: cal.date(byAdding: .day, value: d, to: now)!,
                        renewable: true)
        }
        XCTAssertEqual(urgency(for: loan(daysFromNow: -2), now: now), .overdue)
        XCTAssertEqual(urgency(for: loan(daysFromNow: 0), now: now), .dueToday)
        XCTAssertEqual(urgency(for: loan(daysFromNow: 2), now: now), .soon)
        XCTAssertEqual(urgency(for: loan(daysFromNow: 14), now: now), .fine)
    }
}
