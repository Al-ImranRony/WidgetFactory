import Foundation
import SwiftData
@testable import WidgetFactoryCore

/// Fixed time and an in-memory store, so no test depends on the clock, the time zone or the disk.
enum Fixture {
    static let calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        return calendar
    }()

    /// Friday 25 December 2026, 10:00 UTC.
    static let now = calendar.date(from: DateComponents(year: 2026, month: 12, day: 25, hour: 10))!

    /// Midnight at the start of the day `offset` days from `now`.
    static func day(_ offset: Int) -> Date {
        calendar.date(byAdding: .day, value: offset, to: calendar.startOfDay(for: now))!
    }

    static func time(_ dayOffset: Int, hour: Int, minute: Int = 0) -> Date {
        calendar.date(byAdding: DateComponents(hour: hour, minute: minute), to: day(dayOffset))!
    }

    /// A repository on a fresh in-memory store. The returned value keeps the container alive for
    /// as long as the test holds it.
    static func makeStore() throws -> Store {
        let container = try TodoStore.makeContainer(inMemory: true, groupContainerURL: nil)
        return Store(container: container, repository: TodoRepository(context: ModelContext(container)))
    }

    struct Store {
        let container: ModelContainer
        let repository: TodoRepository
    }
}
