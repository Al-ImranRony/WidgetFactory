import Foundation

/// The built-in lists on the home screen. Membership is computed from each task's fields, so a
/// task can appear in several of them at once.
public enum SmartList: String, CaseIterable, Identifiable, Codable, Sendable {
    case today
    case starred
    case scheduled
    case reminders
    case all

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .today: "Do Today"
        case .starred: "Starred"
        case .scheduled: "Scheduled"
        case .reminders: "Reminders"
        case .all: "Tasks"
        }
    }

    public var symbol: String {
        switch self {
        case .today: "calendar.day.timeline.right"
        case .starred: "star.square"
        case .scheduled: "calendar"
        case .reminders: "deskclock"
        case .all: "app.badge.checkmark"
        }
    }

    public var colorHex: String {
        switch self {
        case .today: "#026C47"
        case .starred: "#B7950B"
        case .scheduled: "#780909"
        case .reminders: "#0C2965"
        case .all: "#441587"
        }
    }

    /// Whether an open task belongs in this list. Completed tasks never do; see
    /// `containsCompleted(_:now:calendar:)` for the "Completed" section.
    public func contains(_ item: TodoItem, now: Date = .now, calendar: Calendar = .current) -> Bool {
        guard !item.isCompleted else { return false }
        switch self {
        case .today:
            // Due today, or overdue. A task due at 00:00 tomorrow is not included.
            guard let dueDate = item.dueDate else { return false }
            return dueDate < calendar.startOfNextDay(after: now)
        case .starred:
            return item.isStarred
        case .scheduled:
            return item.dueDate != nil
        case .reminders:
            return item.reminderDate != nil
        case .all:
            return true
        }
    }

    /// Whether a completed task should be listed under this list's "Completed" section.
    ///
    /// *Do Today* shows what was finished today, whatever its due date, so the section reads as
    /// the day's achievements. The other lists show completed tasks that still match the list.
    public func containsCompleted(_ item: TodoItem, now: Date = .now, calendar: Calendar = .current) -> Bool {
        guard item.isCompleted else { return false }
        switch self {
        case .today:
            guard let completedAt = item.completedAt else { return false }
            return calendar.isDate(completedAt, inSameDayAs: now)
        case .starred:
            return item.isStarred
        case .scheduled:
            return item.dueDate != nil
        case .reminders:
            return item.reminderDate != nil
        case .all:
            return true
        }
    }
}

extension Calendar {
    /// Midnight at the end of the day containing `date`.
    public func startOfNextDay(after date: Date) -> Date {
        let start = startOfDay(for: date)
        return self.date(byAdding: .day, value: 1, to: start) ?? start.addingTimeInterval(86_400)
    }
}
