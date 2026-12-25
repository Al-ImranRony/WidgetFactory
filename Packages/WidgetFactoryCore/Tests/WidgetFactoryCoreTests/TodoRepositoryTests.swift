import Foundation
import SwiftData
import Testing
@testable import WidgetFactoryCore

@Suite("Repository")
struct TodoRepositoryTests {
    private let now = Fixture.now
    private let calendar = Fixture.calendar

    // MARK: Tasks

    @Test("Adding a task trims its title and stores its fields")
    func addItem() throws {
        let store = try Fixture.makeStore()
        let item = try store.repository.addItem(
            title: "  Buy milk \n", dueDate: Fixture.day(0), priority: .high, isStarred: true, now: now)

        let fetched = try #require(try store.repository.item(id: item.id))
        #expect(fetched.title == "Buy milk")
        #expect(fetched.dueDate == Fixture.day(0))
        #expect(fetched.priority == .high)
        #expect(fetched.isStarred)
        #expect(fetched.createdAt == now)
        #expect(!fetched.isCompleted)
    }

    @Test("A blank title is rejected and nothing is stored", arguments: ["", "   ", "\n\t"])
    func rejectsBlankTitle(title: String) throws {
        let store = try Fixture.makeStore()
        #expect(throws: TodoError.emptyTitle) {
            try store.repository.addItem(title: title)
        }
        #expect(try store.repository.allItems().isEmpty)
    }

    @Test("Completing a task records when; re-opening clears it")
    func completionTimestamp() throws {
        let store = try Fixture.makeStore()
        let item = try store.repository.addItem(title: "A")

        try store.repository.setCompleted(item, true, now: now)
        #expect(item.isCompleted)
        #expect(item.completedAt == now)

        try store.repository.setCompleted(item, false, now: now)
        #expect(!item.isCompleted)
        #expect(item.completedAt == nil)
    }

    @Test("Completing a task that is already complete keeps the original completion time")
    func completingTwiceIsIdempotent() throws {
        let store = try Fixture.makeStore()
        let item = try store.repository.addItem(title: "A")

        try store.repository.setCompleted(item, true, now: Fixture.time(0, hour: 8))
        try store.repository.setCompleted(item, true, now: Fixture.time(0, hour: 9))
        #expect(item.completedAt == Fixture.time(0, hour: 8))

        try store.repository.setCompleted(item, false, now: now)
        try store.repository.setCompleted(item, false, now: now)
        #expect(item.completedAt == nil)
    }

    @Test("A saved change is visible to a second context on the same container")
    func visibleAcrossContexts() throws {
        let store = try Fixture.makeStore()
        let item = try store.repository.addItem(title: "A")
        try store.repository.setCompleted(item, true, now: now)

        // An App Intent running inside the app works this way. The widget extension is a separate
        // process with its own container; that case is covered by the app's tests.
        let other = TodoRepository(context: ModelContext(store.container))
        #expect(try other.item(id: item.id)?.isCompleted == true)
    }

    @Test("Deleting a task removes it")
    func delete() throws {
        let store = try Fixture.makeStore()
        let item = try store.repository.addItem(title: "A")
        let id = item.id
        try store.repository.delete(item)
        #expect(try store.repository.item(id: id) == nil)
    }

    @Test("Deleting completed tasks leaves open ones")
    func deleteCompleted() throws {
        let store = try Fixture.makeStore()
        let done = try store.repository.addItem(title: "done")
        try store.repository.setCompleted(done, true)
        try store.repository.addItem(title: "open")

        let doneID = done.id
        #expect(try store.repository.deleteCompleted() == [doneID])
        #expect(try store.repository.allItems().map(\.title) == ["open"])
    }

    @Test("Focus time accumulates and ignores non-positive values")
    func focusTime() throws {
        let store = try Fixture.makeStore()
        let item = try store.repository.addItem(title: "A")
        try store.repository.addFocus(seconds: 600, to: item)
        try store.repository.addFocus(seconds: 300, to: item)
        try store.repository.addFocus(seconds: -50, to: item)
        #expect(item.focusSeconds == 900)
    }

    // MARK: Querying

    @Test("Listing a source returns its open tasks, sorted")
    func itemsInSource() throws {
        let store = try Fixture.makeStore()
        try store.repository.addItem(title: "tomorrow", dueDate: Fixture.day(1))
        try store.repository.addItem(title: "today", dueDate: Fixture.day(0))
        try store.repository.addItem(title: "overdue", dueDate: Fixture.day(-1))
        let done = try store.repository.addItem(title: "done", dueDate: Fixture.day(0))
        try store.repository.setCompleted(done, true, now: now)

        let open = try store.repository.items(in: .smart(.today), now: now, calendar: calendar)
        #expect(open.map(\.title) == ["overdue", "today"])

        let withCompleted = try store.repository.items(
            in: .smart(.today), includeCompleted: true, now: now, calendar: calendar)
        #expect(withCompleted.map(\.title) == ["overdue", "today", "done"])
    }

    @Test("Smart-list counts reflect open tasks only")
    func counts() throws {
        let store = try Fixture.makeStore()
        try store.repository.addItem(title: "A", dueDate: Fixture.day(0), isStarred: true)
        try store.repository.addItem(title: "B", dueDate: Fixture.day(4), reminderDate: Fixture.time(4, hour: 9))
        let done = try store.repository.addItem(title: "C", dueDate: Fixture.day(0), isStarred: true)
        try store.repository.setCompleted(done, true, now: now)

        let counts = try store.repository.smartListCounts(now: now, calendar: calendar)
        #expect(counts == [.today: 1, .starred: 1, .scheduled: 2, .reminders: 1, .all: 2])
    }

    // MARK: Lists

    @Test("Deleting a list deletes the tasks in it and nothing else")
    func deleteListCascades() throws {
        let store = try Fixture.makeStore()
        let work = try store.repository.addList(name: "Work")
        try store.repository.addItem(title: "in list", list: work)
        try store.repository.addItem(title: "loose")

        try store.repository.deleteList(work)

        #expect(try store.repository.lists().isEmpty)
        #expect(try store.repository.allItems().map(\.title) == ["loose"])
    }

    @Test("A descriptor is available for smart lists and existing custom lists only")
    func descriptors() throws {
        let store = try Fixture.makeStore()
        let work = try store.repository.addList(name: "Work", symbol: "briefcase.fill", colorHex: "#123456")

        #expect(try store.repository.descriptor(for: .smart(.today))?.title == "Do Today")
        let custom = try #require(try store.repository.descriptor(for: .custom(work.id)))
        #expect(custom.title == "Work")
        #expect(custom.symbol == "briefcase.fill")
        #expect(custom.colorHex == "#123456")
        #expect(try store.repository.descriptor(for: .custom(UUID())) == nil)
    }

    // MARK: Drafts

    @Test("Applying a draft rewrites the task, normalising the due date to the start of its day")
    func applyDraft() throws {
        let store = try Fixture.makeStore()
        let work = try store.repository.addList(name: "Work")
        let item = try store.repository.addItem(title: "Old", reminderDate: Fixture.time(0, hour: 12), isStarred: true)

        var draft = TodoDraft(item: item, now: now, calendar: calendar)
        draft.title = " New "
        draft.hasDueDate = true
        draft.dueDate = Fixture.time(2, hour: 17, minute: 30)
        draft.hasReminder = false
        draft.isStarred = false
        draft.priority = .medium
        draft.listID = work.id
        try store.repository.apply(draft, to: item, calendar: calendar)

        #expect(item.title == "New")
        #expect(item.dueDate == Fixture.day(2))
        #expect(item.reminderDate == nil)
        #expect(!item.isStarred)
        #expect(item.priority == .medium)
        #expect(item.list?.id == work.id)
    }

    @Test("Applying a draft with a blank title is rejected and leaves the task unchanged")
    func applyBlankDraft() throws {
        let store = try Fixture.makeStore()
        let item = try store.repository.addItem(title: "Keep")
        var draft = TodoDraft(item: item)
        draft.title = "  "

        #expect(throws: TodoError.emptyTitle) {
            try store.repository.apply(draft, to: item)
        }
        #expect(item.title == "Keep")
    }

    // MARK: Import

    @Test("Importing the same sample tasks twice adds them once")
    func importIsIdempotent() throws {
        let store = try Fixture.makeStore()
        let remote = [
            RemoteTodo(id: 1, todo: "Do something nice", completed: false, userId: 1),
            RemoteTodo(id: 2, todo: "Memorize a poem", completed: true, userId: 2),
        ]

        #expect(try store.repository.importRemote(remote, now: now) == 2)
        #expect(try store.repository.importRemote(remote, now: now) == 0)

        let items = try store.repository.allItems()
        #expect(items.count == 2)
        let completed = try #require(items.first { $0.remoteID == 2 })
        #expect(completed.isCompleted)
    }

    @Test("Imported tasks that arrive completed do not count as finished today")
    func importDoesNotInflateStatistics() throws {
        let store = try Fixture.makeStore()
        let remote = (1...5).map { RemoteTodo(id: $0, todo: "Sample \($0)", completed: true, userId: 1) }
        try store.repository.importRemote(remote, now: now)

        let items = try store.repository.allItems()
        #expect(TodoStats.progress(for: items, now: now, calendar: calendar) == DayProgress(completed: 0, total: 0))
        #expect(TodoStats.streak(for: items, now: now, calendar: calendar) == 0)
        #expect(TodoStats.dailyCompletions(for: items, now: now, calendar: calendar).allSatisfy { $0.count == 0 })
    }

    @Test("An import skips duplicates within one response and tasks with blank text")
    func importSkipsBadRows() throws {
        let store = try Fixture.makeStore()
        let remote = [
            RemoteTodo(id: 7, todo: "Once", completed: false, userId: 1),
            RemoteTodo(id: 7, todo: "Once again", completed: false, userId: 1),
            RemoteTodo(id: 8, todo: "   ", completed: false, userId: 1),
        ]
        #expect(try store.repository.importRemote(remote) == 1)
        #expect(try store.repository.allItems().map(\.title) == ["Once"])
    }

    // MARK: Sample data

    @Test("Seeding fills an empty store once")
    func seeding() throws {
        let store = try Fixture.makeStore()
        try SampleData.seedIfEmpty(store.repository, now: now, calendar: calendar)
        let count = try store.repository.allItems().count
        #expect(count > 0)
        #expect(try store.repository.lists().count == 3)

        try SampleData.seedIfEmpty(store.repository, now: now, calendar: calendar)
        #expect(try store.repository.allItems().count == count)
    }
}

@Suite("Store")
struct TodoStoreTests {
    @Test("Without an App Group the store falls back to Application Support")
    func fallbackLocation() {
        let url = TodoStore.storeURL(groupContainerURL: nil)
        #expect(url.lastPathComponent == "WidgetFactory.store")
        #expect(url.deletingLastPathComponent().standardizedFileURL == URL.applicationSupportDirectory.standardizedFileURL)
    }

    @Test("With an App Group the store lives inside it")
    func groupLocation() {
        let group = URL(filePath: "/tmp/group", directoryHint: .isDirectory)
        #expect(TodoStore.storeURL(groupContainerURL: group).path() == "/tmp/group/WidgetFactory.store")
    }

    @Test("Data written to disk is there when the store is opened again")
    func persistsAcrossContainers() throws {
        let directory = URL.temporaryDirectory.appending(path: "WidgetFactoryTests-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: directory) }

        do {
            let container = try TodoStore.makeContainer(inMemory: false, groupContainerURL: directory)
            try TodoRepository(context: ModelContext(container)).addItem(title: "Survives relaunch")
        }

        let reopened = try TodoStore.makeContainer(inMemory: false, groupContainerURL: directory)
        let titles = try TodoRepository(context: ModelContext(reopened)).allItems().map(\.title)
        #expect(titles == ["Survives relaunch"])
    }

    @Test("Separate in-memory stores do not share data")
    func inMemoryStoresAreIsolated() throws {
        let first = try Fixture.makeStore()
        let second = try Fixture.makeStore()
        try first.repository.addItem(title: "Only in first")
        #expect(try second.repository.allItems().isEmpty)
    }
}

@Suite("Repository: links, stars, reminders, lists")
struct TodoRepositoryExtrasTests {
    @Test("Links to existing things can be opened; links to deleted things cannot")
    func canOpen() throws {
        let store = try Fixture.makeStore()
        let list = try store.repository.addList(name: "Work")
        let item = try store.repository.addItem(title: "A", list: list)
        let itemID = item.id
        let listID = list.id

        #expect(try store.repository.canOpen(.item(itemID)))
        #expect(try store.repository.canOpen(.focus(itemID)))
        #expect(try store.repository.canOpen(.list(.custom(listID))))
        #expect(try store.repository.canOpen(.list(.smart(.today))))
        #expect(try store.repository.canOpen(.newItem))

        try store.repository.deleteList(list)

        #expect(try !store.repository.canOpen(.item(itemID)))
        #expect(try !store.repository.canOpen(.focus(itemID)))
        #expect(try !store.repository.canOpen(.list(.custom(listID))))
    }

    @Test("Starring and setting a reminder are stored")
    func starAndReminder() throws {
        let store = try Fixture.makeStore()
        let item = try store.repository.addItem(title: "A")

        try store.repository.setStarred(item, true)
        try store.repository.setReminder(item, Fixture.time(0, hour: 18))
        #expect(item.isStarred)
        #expect(item.reminderDate == Fixture.time(0, hour: 18))

        try store.repository.setReminder(item, nil)
        #expect(item.reminderDate == nil)
    }

    @Test("Renaming a list trims the name and rejects a blank one")
    func updateList() throws {
        let store = try Fixture.makeStore()
        let list = try store.repository.addList(name: "Work")

        try store.repository.updateList(list, name: " Office ", symbol: "building.2.fill", colorHex: "#111111")
        #expect(list.name == "Office")
        #expect(list.symbol == "building.2.fill")
        #expect(list.colorHex == "#111111")

        #expect(throws: TodoError.emptyTitle) {
            try store.repository.updateList(list, name: " ", symbol: "x", colorHex: "#000000")
        }
        #expect(list.name == "Office")
    }
}

@Suite("Grouping and due labels")
struct TodoGroupingTests {
    private let now = Fixture.now
    private let calendar = Fixture.calendar

    @Test("Open tasks are split into Overdue, Today, Upcoming and Someday, in that order")
    func sections() {
        let items = [
            TodoItem(title: "someday"),
            TodoItem(title: "upcoming", dueDate: Fixture.day(1)),
            TodoItem(title: "today", dueDate: Fixture.day(0)),
            TodoItem(title: "overdue", dueDate: Fixture.day(-1)),
            TodoItem(title: "done", isCompleted: true, completedAt: now, dueDate: Fixture.day(0)),
        ]
        let sections = TodoGrouping.sections(for: items, now: now, calendar: calendar)

        #expect(sections.map(\.kind) == [.overdue, .today, .upcoming, .someday])
        #expect(sections.map { $0.items.map(\.title) } == [["overdue"], ["today"], ["upcoming"], ["someday"]])
    }

    @Test("Empty sections are left out")
    func skipsEmptySections() {
        let sections = TodoGrouping.sections(for: [TodoItem(title: "A")], now: now, calendar: calendar)
        #expect(sections.map(\.kind) == [.someday])
        #expect(TodoGrouping.sections(for: [], now: now, calendar: calendar).isEmpty)
    }

    @Test("Midnight belongs to the day it starts")
    func boundaries() {
        func kind(_ date: Date) -> TodoSectionKind {
            TodoSectionKind.kind(for: TodoItem(title: "A", dueDate: date), now: now, calendar: calendar)
        }
        #expect(kind(Fixture.day(0)) == .today)
        #expect(kind(Fixture.day(0).addingTimeInterval(-1)) == .overdue)
        #expect(kind(Fixture.day(1)) == .upcoming)
        #expect(kind(Fixture.day(1).addingTimeInterval(-1)) == .today)
    }

    @Test("Nearby days are named")
    func relativeLabels() {
        #expect(DueLabel.text(for: Fixture.day(0), now: now, calendar: calendar) == "Today")
        #expect(DueLabel.text(for: Fixture.day(1), now: now, calendar: calendar) == "Tomorrow")
        #expect(DueLabel.text(for: Fixture.day(-1), now: now, calendar: calendar) == "Yesterday")
    }

    @Test("Other days are short dates, with the year only when it differs")
    func absoluteLabels() {
        let locale = Locale(identifier: "en_GB")
        #expect(DueLabel.text(for: Fixture.day(3), now: now, calendar: calendar, locale: locale) == "28 Dec")
        #expect(DueLabel.text(for: Fixture.day(10), now: now, calendar: calendar, locale: locale) == "4 Jan 2027")
    }
}
