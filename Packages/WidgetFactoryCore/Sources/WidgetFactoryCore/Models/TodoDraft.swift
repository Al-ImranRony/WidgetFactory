import Foundation

/// The editable form of a task.
///
/// The editor works on a draft so that cancelling leaves the stored task untouched, and so the
/// rules about what a new task starts with can be tested without any UI.
public struct TodoDraft: Equatable, Sendable {
    public var title = ""
    public var notes = ""
    public var hasDueDate = false
    public var dueDate: Date
    public var hasReminder = false
    public var reminderDate: Date
    public var priority: Priority = .none
    public var isStarred = false
    public var listID: UUID?

    /// A draft for a new task, pre-filled so the task lands in the list it was created from.
    public init(defaultsFor source: ListSource? = nil, now: Date = .now, calendar: Calendar = .current) {
        dueDate = calendar.startOfDay(for: now)
        reminderDate = Self.nextFullHour(after: now, calendar: calendar)

        switch source {
        case .smart(.today), .smart(.scheduled):
            hasDueDate = true
        case .smart(.starred):
            isStarred = true
        case .smart(.reminders):
            hasReminder = true
        case .custom(let id):
            listID = id
        case .smart(.all), nil:
            break
        }
    }

    /// A draft holding an existing task's values.
    public init(item: TodoItem, now: Date = .now, calendar: Calendar = .current) {
        title = item.title
        notes = item.notes
        hasDueDate = item.dueDate != nil
        dueDate = item.dueDate ?? calendar.startOfDay(for: now)
        hasReminder = item.reminderDate != nil
        reminderDate = item.reminderDate ?? Self.nextFullHour(after: now, calendar: calendar)
        priority = item.priority
        isStarred = item.isStarred
        listID = item.list?.id
    }

    public var trimmedTitle: String {
        title.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    public var isValid: Bool {
        !trimmedTitle.isEmpty
    }

    /// The due day to store, normalised to the start of the day, or `nil` when the task has none.
    public func resolvedDueDate(calendar: Calendar = .current) -> Date? {
        hasDueDate ? calendar.startOfDay(for: dueDate) : nil
    }

    public var resolvedReminderDate: Date? {
        hasReminder ? reminderDate : nil
    }

    static func nextFullHour(after date: Date, calendar: Calendar) -> Date {
        let hour = calendar.dateInterval(of: .hour, for: date)?.start ?? date
        return calendar.date(byAdding: .hour, value: 1, to: hour) ?? date.addingTimeInterval(3600)
    }
}
