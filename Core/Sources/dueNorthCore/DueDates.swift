import Foundation

public enum DueUrgency { case overdue, dueToday, soon, fine }

public func urgency(for loan: Loan, now: Date = Date(),
                    calendar: Calendar = .current, soonDays: Int = 3) -> DueUrgency {
    if loan.dueDate < now && !calendar.isDate(loan.dueDate, inSameDayAs: now) { return .overdue }
    if calendar.isDate(loan.dueDate, inSameDayAs: now) { return .dueToday }
    let days = calendar.dateComponents([.day], from: now, to: loan.dueDate).day ?? Int.max
    return days <= soonDays ? .soon : .fine
}
