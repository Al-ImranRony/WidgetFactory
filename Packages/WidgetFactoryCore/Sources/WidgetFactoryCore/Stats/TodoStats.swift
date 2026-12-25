import Foundation

/// How much of today's work is done.
public struct DayProgress: Equatable, Sendable {
    /// Tasks completed today.
    public let completed: Int
    /// Tasks completed today plus open tasks that are due today or overdue.
    public let total: Int

    public init(completed: Int, total: Int) {
        self.completed = completed
        self.total = total
    }

    public var remaining: Int { total - completed }

    /// Between 0 and 1. A day with nothing planned counts as 0, not as complete.
    public var fraction: Double {
        total == 0 ? 0 : Double(completed) / Double(total)
    }

    public var isAllDone: Bool { total > 0 && remaining == 0 }
}

/// The number of tasks completed on one day.
public struct DayCount: Identifiable, Equatable, Sendable {
    /// The start of the day.
    public let day: Date
    public let count: Int

    public var id: Date { day }

    public init(day: Date, count: Int) {
        self.day = day
        self.count = count
    }
}

/// Figures shown on the home screen, the insights screen and the Lock Screen widgets.
public enum TodoStats {
    public static func progress(
        for items: [TodoItem],
        now: Date = .now,
        calendar: Calendar = .current
    ) -> DayProgress {
        let completed = items.count { SmartList.today.containsCompleted($0, now: now, calendar: calendar) }
        let open = items.count { SmartList.today.contains($0, now: now, calendar: calendar) }
        return DayProgress(completed: completed, total: completed + open)
    }

    /// Completions per day for the last `days` days, oldest first, ending with today. Days with no
    /// completions are included with a count of zero.
    public static func dailyCompletions(
        for items: [TodoItem],
        days: Int = 7,
        now: Date = .now,
        calendar: Calendar = .current
    ) -> [DayCount] {
        let today = calendar.startOfDay(for: now)
        let counts = completionsByDay(items, calendar: calendar)
        return (0..<max(days, 0)).reversed().compactMap { offset in
            guard let day = calendar.date(byAdding: .day, value: -offset, to: today) else { return nil }
            return DayCount(day: day, count: counts[day, default: 0])
        }
    }

    /// The number of consecutive days, ending today, with at least one completed task. A day that
    /// has not seen a completion yet does not break the streak: it is counted from yesterday.
    public static func streak(
        for items: [TodoItem],
        now: Date = .now,
        calendar: Calendar = .current
    ) -> Int {
        let activeDays = Set(completionsByDay(items, calendar: calendar).keys)
        let today = calendar.startOfDay(for: now)
        var day = today
        if !activeDays.contains(day) {
            guard let yesterday = calendar.date(byAdding: .day, value: -1, to: today) else { return 0 }
            day = yesterday
        }

        var streak = 0
        while activeDays.contains(day) {
            streak += 1
            guard let previous = calendar.date(byAdding: .day, value: -1, to: day) else { break }
            day = previous
        }
        return streak
    }

    private static func completionsByDay(_ items: [TodoItem], calendar: Calendar) -> [Date: Int] {
        var counts: [Date: Int] = [:]
        for item in items where item.isCompleted {
            guard let completedAt = item.completedAt else { continue }
            counts[calendar.startOfDay(for: completedAt), default: 0] += 1
        }
        return counts
    }
}
