import Foundation
import Testing
@testable import WidgetFactoryCore

@Suite("Smart lists")
struct SmartListTests {
    private let now = Fixture.now
    private let calendar = Fixture.calendar

    private func contains(_ list: SmartList, _ item: TodoItem) -> Bool {
        list.contains(item, now: now, calendar: calendar)
    }

    // MARK: Do Today

    @Test("A task due at 00:00 today is in Do Today")
    func dueAtStartOfTodayIsToday() {
        #expect(contains(.today, TodoItem(title: "A", dueDate: Fixture.day(0))))
    }

    @Test("A task due at 00:00 tomorrow is not in Do Today")
    func dueAtStartOfTomorrowIsNotToday() {
        #expect(!contains(.today, TodoItem(title: "A", dueDate: Fixture.day(1))))
    }

    @Test("A task due one second before midnight tonight is in Do Today")
    func dueLateTonightIsToday() {
        let lastSecond = Fixture.day(1).addingTimeInterval(-1)
        #expect(contains(.today, TodoItem(title: "A", dueDate: lastSecond)))
    }

    @Test("An overdue task stays in Do Today until it is done")
    func overdueIsToday() {
        let item = TodoItem(title: "A", dueDate: Fixture.day(-3))
        #expect(contains(.today, item))
        #expect(item.isOverdue(now: now, calendar: calendar))
    }

    @Test("A task due today is not overdue")
    func dueTodayIsNotOverdue() {
        #expect(!TodoItem(title: "A", dueDate: Fixture.day(0)).isOverdue(now: now, calendar: calendar))
    }

    @Test("A task without a due date is not in Do Today")
    func undatedIsNotToday() {
        #expect(!contains(.today, TodoItem(title: "A")))
    }

    // MARK: The other lists

    @Test("Each list matches on its own field")
    func membershipByField() {
        let starred = TodoItem(title: "A", isStarred: true)
        let scheduled = TodoItem(title: "B", dueDate: Fixture.day(9))
        let reminding = TodoItem(title: "C", reminderDate: Fixture.time(0, hour: 15))
        let plain = TodoItem(title: "D")

        #expect(contains(.starred, starred) && !contains(.starred, plain))
        #expect(contains(.scheduled, scheduled) && !contains(.scheduled, plain))
        #expect(contains(.reminders, reminding) && !contains(.reminders, plain))
        for item in [starred, scheduled, reminding, plain] {
            #expect(contains(.all, item))
        }
    }

    @Test("A completed task is in no smart list", arguments: SmartList.allCases)
    func completedIsExcluded(list: SmartList) {
        let item = TodoItem(
            title: "A",
            isCompleted: true,
            completedAt: now,
            dueDate: Fixture.day(0),
            reminderDate: Fixture.time(0, hour: 15),
            isStarred: true
        )
        #expect(!contains(list, item))
    }

    // MARK: Completed sections

    @Test("Do Today's completed section shows what was finished today, whatever its due date")
    func completedTodaySection() {
        let finishedToday = TodoItem(title: "A", isCompleted: true, completedAt: Fixture.time(0, hour: 8))
        let finishedYesterday = TodoItem(
            title: "B", isCompleted: true, completedAt: Fixture.time(-1, hour: 8), dueDate: Fixture.day(0))

        #expect(SmartList.today.containsCompleted(finishedToday, now: now, calendar: calendar))
        #expect(!SmartList.today.containsCompleted(finishedYesterday, now: now, calendar: calendar))
    }

    @Test("An open task is never in a completed section", arguments: SmartList.allCases)
    func openIsNotCompleted(list: SmartList) {
        let item = TodoItem(title: "A", dueDate: Fixture.day(0), reminderDate: now, isStarred: true)
        #expect(!list.containsCompleted(item, now: now, calendar: calendar))
    }
}

@Suite("List sources")
struct ListSourceTests {
    @Test("rawID round-trips for every smart list", arguments: SmartList.allCases)
    func smartRoundTrip(list: SmartList) {
        let source = ListSource.smart(list)
        #expect(ListSource(rawID: source.rawID) == source)
    }

    @Test("rawID round-trips for a custom list")
    func customRoundTrip() {
        let source = ListSource.custom(UUID())
        #expect(ListSource(rawID: source.rawID) == source)
    }

    @Test(
        "Malformed identifiers are rejected",
        arguments: ["", "today", "smart:", "smart:nope", "list:not-a-uuid", "other:today", ":"]
    )
    func rejectsGarbage(rawID: String) {
        #expect(ListSource(rawID: rawID) == nil)
    }

    @Test("A custom list contains only its own open tasks")
    func customMembership() throws {
        let store = try Fixture.makeStore()
        let work = try store.repository.addList(name: "Work")
        let home = try store.repository.addList(name: "Home")
        let inWork = try store.repository.addItem(title: "A", list: work)
        let inHome = try store.repository.addItem(title: "B", list: home)
        let done = try store.repository.addItem(title: "C", list: work)
        try store.repository.setCompleted(done, true)

        let source = ListSource.custom(work.id)
        #expect(source.contains(inWork))
        #expect(!source.contains(inHome))
        #expect(!source.contains(done))
        #expect(source.containsCompleted(done))
    }
}
