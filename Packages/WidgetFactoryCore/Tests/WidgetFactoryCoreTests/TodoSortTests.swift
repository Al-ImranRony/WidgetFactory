import Foundation
import Testing
@testable import WidgetFactoryCore

@Suite("Sorting")
struct TodoSortTests {
    private func titles(_ sort: TodoSort, _ items: [TodoItem]) -> [String] {
        sort.sorted(items).map(\.title)
    }

    @Test("Smart order: earliest due first, undated last")
    func smartOrdersByDueDate() {
        let items = [
            TodoItem(title: "undated", createdAt: Fixture.time(0, hour: 1)),
            TodoItem(title: "tomorrow", dueDate: Fixture.day(1)),
            TodoItem(title: "overdue", dueDate: Fixture.day(-2)),
            TodoItem(title: "today", dueDate: Fixture.day(0)),
        ]
        #expect(titles(.smart, items) == ["overdue", "today", "tomorrow", "undated"])
    }

    @Test("Smart order breaks a due-date tie by priority, then by age")
    func smartTieBreaks() {
        let items = [
            TodoItem(title: "low, old", createdAt: Fixture.time(0, hour: 1), dueDate: Fixture.day(0), priority: .low),
            TodoItem(title: "high", createdAt: Fixture.time(0, hour: 3), dueDate: Fixture.day(0), priority: .high),
            TodoItem(title: "low, new", createdAt: Fixture.time(0, hour: 2), dueDate: Fixture.day(0), priority: .low),
        ]
        #expect(titles(.smart, items) == ["high", "low, old", "low, new"])
    }

    @Test("Open tasks come before completed ones in every order", arguments: TodoSort.allCases)
    func openBeforeCompleted(sort: TodoSort) {
        let items = [
            TodoItem(title: "done", isCompleted: true, completedAt: Fixture.now, dueDate: Fixture.day(-5), priority: .high),
            TodoItem(title: "open", createdAt: Fixture.now),
        ]
        #expect(titles(sort, items) == ["open", "done"])
    }

    @Test("Completed tasks are ordered most recently finished first")
    func completedNewestFirst() {
        let items = [
            TodoItem(title: "earlier", isCompleted: true, completedAt: Fixture.time(0, hour: 7)),
            TodoItem(title: "later", isCompleted: true, completedAt: Fixture.time(0, hour: 9)),
        ]
        #expect(titles(.smart, items) == ["later", "earlier"])
    }

    @Test("Priority order puts high first")
    func priorityOrder() {
        let items = [
            TodoItem(title: "none"),
            TodoItem(title: "high", priority: .high),
            TodoItem(title: "medium", priority: .medium),
        ]
        #expect(titles(.priority, items) == ["high", "medium", "none"])
    }

    @Test("Title order is natural: Task 2 before Task 10")
    func titleOrder() {
        let items = [TodoItem(title: "Task 10"), TodoItem(title: "task 2"), TodoItem(title: "Apple")]
        #expect(titles(.title, items) == ["Apple", "task 2", "Task 10"])
    }

    @Test("Newest order puts the latest created first")
    func newestOrder() {
        let items = [
            TodoItem(title: "old", createdAt: Fixture.time(-1, hour: 1)),
            TodoItem(title: "new", createdAt: Fixture.time(0, hour: 1)),
        ]
        #expect(titles(.newest, items) == ["new", "old"])
    }

    @Test("Identical tasks keep a stable order across repeated sorts")
    func stableForEqualItems() {
        let items = (0..<20).map { _ in TodoItem(title: "same", createdAt: Fixture.now) }
        let first = TodoSort.smart.sorted(items).map(\.id)
        let second = TodoSort.smart.sorted(items.shuffled()).map(\.id)
        #expect(first == second)
    }
}
