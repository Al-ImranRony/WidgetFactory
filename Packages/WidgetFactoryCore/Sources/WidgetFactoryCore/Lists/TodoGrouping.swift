import Foundation

/// The sections a task list is divided into when it is in smart order.
public enum TodoSectionKind: String, CaseIterable, Identifiable, Sendable {
    case overdue
    case today
    case upcoming
    case someday

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .overdue: "Overdue"
        case .today: "Today"
        case .upcoming: "Upcoming"
        case .someday: "Someday"
        }
    }

    public static func kind(for item: TodoItem, now: Date = .now, calendar: Calendar = .current) -> TodoSectionKind {
        guard let dueDate = item.dueDate else { return .someday }
        if dueDate < calendar.startOfDay(for: now) { return .overdue }
        if dueDate < calendar.startOfNextDay(after: now) { return .today }
        return .upcoming
    }
}

public struct TodoSection: Identifiable {
    public let kind: TodoSectionKind
    public let items: [TodoItem]

    public var id: String { kind.id }
}

public enum TodoGrouping {
    /// Splits open tasks into Overdue, Today, Upcoming and Someday, in that order, leaving out
    /// empty sections. Each section keeps the smart order.
    public static func sections(
        for items: [TodoItem],
        now: Date = .now,
        calendar: Calendar = .current
    ) -> [TodoSection] {
        let open = TodoSort.smart.sorted(items.filter { !$0.isCompleted })
        let grouped = Dictionary(grouping: open) { TodoSectionKind.kind(for: $0, now: now, calendar: calendar) }
        return TodoSectionKind.allCases.compactMap { kind in
            grouped[kind].map { TodoSection(kind: kind, items: $0) }
        }
    }
}

/// The short text shown for a task's due day.
public enum DueLabel {
    /// "Today", "Tomorrow" or "Yesterday" for those days; otherwise a short date such as
    /// "28 Dec", with the year added when it is not the current one.
    public static func text(
        for dueDate: Date,
        now: Date = .now,
        calendar: Calendar = .current,
        locale: Locale = .current
    ) -> String {
        let today = calendar.startOfDay(for: now)
        let day = calendar.startOfDay(for: dueDate)
        switch calendar.dateComponents([.day], from: today, to: day).day {
        case 0: return "Today"
        case 1: return "Tomorrow"
        case -1: return "Yesterday"
        default: break
        }

        var style = Date.FormatStyle(locale: locale, calendar: calendar, timeZone: calendar.timeZone)
            .day()
            .month(.abbreviated)
        if !calendar.isDate(dueDate, equalTo: now, toGranularity: .year) {
            style = style.year()
        }
        return dueDate.formatted(style)
    }
}
