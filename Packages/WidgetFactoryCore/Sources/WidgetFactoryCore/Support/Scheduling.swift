import Foundation

/// Decides when a widget timeline needs entries.
public enum TimelinePlanner {
    /// The moments a task widget should have an entry for: now, and the next midnight.
    ///
    /// "Do Today" changes meaning at midnight even if no task is edited, so the widget is given a
    /// second entry computed for the start of tomorrow instead of waiting for a reload.
    public static func entryDates(from now: Date = .now, calendar: Calendar = .current) -> [Date] {
        [now, calendar.startOfNextDay(after: now)]
    }
}

public enum ReminderAction: Equatable, Sendable {
    case schedule(Date)
    case cancel
}

/// Decides what should happen to a task's local notification.
public enum ReminderPlanner {
    public static let snoozeInterval: TimeInterval = 60 * 60

    /// A reminder is scheduled only for an open task whose reminder time is still ahead.
    /// Completing a task, clearing its reminder or letting the time pass all cancel it.
    public static func action(isCompleted: Bool, reminderDate: Date?, now: Date = .now) -> ReminderAction {
        guard !isCompleted, let reminderDate, reminderDate > now else { return .cancel }
        return .schedule(reminderDate)
    }

    public static func snoozeDate(from now: Date = .now) -> Date {
        now.addingTimeInterval(snoozeInterval)
    }
}
