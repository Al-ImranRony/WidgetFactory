import Foundation
import SwiftData

/// A small, realistic data set for SwiftUI previews, UI tests and screenshots.
public enum SampleData {
    /// Launch argument that fills an empty store with the sample data.
    public static let launchArgument = "-seedSampleData"

    /// Inserts the sample lists and tasks. Does nothing if the store already has tasks.
    public static func seedIfEmpty(_ repository: TodoRepository, now: Date = .now, calendar: Calendar = .current) throws {
        guard try repository.allItems().isEmpty else { return }

        let today = calendar.startOfDay(for: now)
        func day(_ offset: Int) -> Date {
            calendar.date(byAdding: .day, value: offset, to: today) ?? today
        }
        func time(_ dayOffset: Int, hour: Int) -> Date {
            calendar.date(byAdding: .hour, value: hour, to: day(dayOffset)) ?? today
        }

        let work = try repository.addList(name: "Work", symbol: "briefcase.fill", colorHex: "#0C2965", now: now)
        let home = try repository.addList(name: "Home", symbol: "house.fill", colorHex: "#026C47", now: now)
        let fitness = try repository.addList(name: "Fitness", symbol: "dumbbell.fill", colorHex: "#C0392B", now: now)

        try repository.addItem(
            title: "Ship the widget release",
            notes: "Tag the build and write the release notes.",
            dueDate: day(0),
            reminderDate: time(0, hour: 16),
            priority: .high,
            isStarred: true,
            list: work,
            now: now.addingTimeInterval(-600)
        )
        try repository.addItem(title: "Review pull requests", dueDate: day(0), priority: .medium, list: work, now: now.addingTimeInterval(-500))
        try repository.addItem(title: "Book dentist appointment", dueDate: day(-1), list: home, now: now.addingTimeInterval(-400))
        try repository.addItem(title: "Evening run, 5 km", dueDate: day(0), reminderDate: time(0, hour: 19), list: fitness, now: now.addingTimeInterval(-300))
        try repository.addItem(title: "Plan the weekend trip", dueDate: day(2), isStarred: true, list: home, now: now.addingTimeInterval(-200))
        try repository.addItem(title: "Prepare sprint demo", dueDate: day(3), priority: .medium, list: work, now: now.addingTimeInterval(-100))
        try repository.addItem(title: "Read two chapters", priority: .low, now: now.addingTimeInterval(-50))

        // A week of history so the insights chart and the streak have something to show.
        let history: [(title: String, daysAgo: Int, list: TodoList?)] = [
            ("Water the plants", 0, home),
            ("Stand-up notes", 0, work),
            ("Morning stretch", 1, fitness),
            ("Pay electricity bill", 1, home),
            ("Fix login bug", 1, work),
            ("Grocery run", 2, home),
            ("Write unit tests", 3, work),
            ("Gym session", 3, fitness),
            ("Call the bank", 5, home),
        ]
        for entry in history {
            let finished = time(-entry.daysAgo, hour: 9)
            let item = try repository.addItem(title: entry.title, dueDate: day(-entry.daysAgo), list: entry.list, now: finished.addingTimeInterval(-3600))
            try repository.setCompleted(item, true, now: min(finished, now))
        }
    }

    /// An in-memory container filled with the sample data, for `#Preview`.
    @MainActor
    public static func previewContainer() -> ModelContainer {
        do {
            let container = try TodoStore.makeContainer(inMemory: true, groupContainerURL: nil)
            try seedIfEmpty(TodoRepository(context: container.mainContext))
            return container
        } catch {
            fatalError("Could not build the preview store: \(error)")
        }
    }
}
