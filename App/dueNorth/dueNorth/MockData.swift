import Foundation
import dueNorthCore

enum MockData {
    static func day(_ offset: Int) -> Date {
        return Calendar.current.date(byAdding: .day, value: offset, to: Date())!
    }
    
    static let loans: [Loan] = [
        Loan(id: "1", title: "The Overstory", author: "Richard Powers", dueDate: day(-1), renewable: false),
        Loan(id: "2", title: "Braiding Sweetgrass", author: "Robin Wall Kimmerer", dueDate: day(2), renewable: true),
        Loan(id: "3", title: "Piranesi", author: "Susanna Clarke", dueDate: day(9), renewable: true)
    ]
    
    static let holds: [Hold] = [
        Hold(id: "h1", title: "Klara and the Sun", status: .readyForPickup(until: day(4))),
        Hold(id: "h2", title: "Project Hail Mary", status: .waiting(position: 3))
    ]
}
