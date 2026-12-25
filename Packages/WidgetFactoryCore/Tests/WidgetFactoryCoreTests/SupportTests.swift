import Foundation
import Testing
@testable import WidgetFactoryCore

@Suite("Deep links")
struct DeepLinkTests {
    static let id = UUID(uuidString: "6F9619FF-8B86-D011-B42D-00C04FC964FF")!

    static let links: [DeepLink] =
        [.item(id), .focus(id), .newItem, .list(.custom(id))] + SmartList.allCases.map { .list(.smart($0)) }

    @Test("Every link survives a round trip through its URL", arguments: links)
    func roundTrip(link: DeepLink) {
        #expect(DeepLink(url: link.url) == link)
    }

    @Test("URLs have the documented shape")
    func urlShape() {
        #expect(DeepLink.item(Self.id).url.absoluteString == "widgetfactory://item/6F9619FF-8B86-D011-B42D-00C04FC964FF")
        #expect(DeepLink.list(.smart(.today)).url.absoluteString == "widgetfactory://list/smart/today")
        #expect(DeepLink.newItem.url.absoluteString == "widgetfactory://new")
    }

    @Test("The scheme is matched without regard to case")
    func schemeCase() {
        #expect(DeepLink(url: URL(string: "WidgetFactory://new")!) == .newItem)
    }

    @Test(
        "Anything else is ignored",
        arguments: [
            "widgetfactory://todo/3",  // version 1's format, still on old widgets
            "widgetfactory://item/3",
            "widgetfactory://item/",
            "widgetfactory://item",
            "widgetfactory://item/6F9619FF-8B86-D011-B42D-00C04FC964FF/extra",
            "widgetfactory://list/smart/nope",
            "widgetfactory://list/custom/nope",
            "widgetfactory://list/today",
            "widgetfactory://new/extra",
            "widgetfactory://",
            "https://example.com/item/6F9619FF-8B86-D011-B42D-00C04FC964FF",
            "otherapp://new",
        ]
    )
    func rejects(string: String) throws {
        let url = try #require(URL(string: string))
        #expect(DeepLink(url: url) == nil)
    }
}

@Suite("Statistics")
struct TodoStatsTests {
    private let now = Fixture.now
    private let calendar = Fixture.calendar

    private func done(_ dayOffset: Int, hour: Int = 9) -> TodoItem {
        TodoItem(title: "done", isCompleted: true, completedAt: Fixture.time(dayOffset, hour: hour))
    }

    @Test("Progress counts today's completions against today's and overdue work")
    func progress() {
        let items = [
            done(0), done(0, hour: 1),
            done(-1),  // yesterday's work is not part of today
            TodoItem(title: "due today", dueDate: Fixture.day(0)),
            TodoItem(title: "overdue", dueDate: Fixture.day(-2)),
            TodoItem(title: "later", dueDate: Fixture.day(3)),
            TodoItem(title: "undated"),
        ]
        let progress = TodoStats.progress(for: items, now: now, calendar: calendar)
        #expect(progress == DayProgress(completed: 2, total: 4))
        #expect(progress.remaining == 2)
        #expect(progress.fraction == 0.5)
        #expect(!progress.isAllDone)
    }

    @Test("An empty day is zero progress, not complete")
    func emptyDay() {
        let progress = TodoStats.progress(for: [], now: now, calendar: calendar)
        #expect(progress.fraction == 0)
        #expect(!progress.isAllDone)
    }

    @Test("A finished day is all done")
    func allDone() {
        #expect(TodoStats.progress(for: [done(0)], now: now, calendar: calendar).isAllDone)
    }

    @Test("Daily completions cover the last seven days, oldest first, with zeroes for idle days")
    func dailyCompletions() {
        let items = [done(0), done(0), done(-2), done(-6), done(-7)]
        let days = TodoStats.dailyCompletions(for: items, now: now, calendar: calendar)

        #expect(days.map(\.day) == (-6...0).map(Fixture.day))
        #expect(days.map(\.count) == [1, 0, 0, 0, 1, 0, 2])
    }

    @Test("A streak counts consecutive days ending today")
    func streakEndingToday() {
        #expect(TodoStats.streak(for: [done(0), done(-1), done(-2)], now: now, calendar: calendar) == 3)
    }

    @Test("A day with nothing done yet does not break the streak")
    func streakEndingYesterday() {
        #expect(TodoStats.streak(for: [done(-1), done(-2)], now: now, calendar: calendar) == 2)
    }

    @Test("A gap ends the streak")
    func streakWithGap() {
        #expect(TodoStats.streak(for: [done(0), done(-2), done(-3)], now: now, calendar: calendar) == 1)
    }

    @Test("No recent completions means no streak")
    func noStreak() {
        #expect(TodoStats.streak(for: [], now: now, calendar: calendar) == 0)
        #expect(TodoStats.streak(for: [done(-2)], now: now, calendar: calendar) == 0)
    }

    @Test("Several completions on one day count once towards the streak")
    func streakCountsDaysNotTasks() {
        #expect(TodoStats.streak(for: [done(0), done(0, hour: 3), done(0, hour: 5)], now: now, calendar: calendar) == 1)
    }
}

@Suite("Scheduling")
struct SchedulingTests {
    @Test("A widget timeline has an entry for now and one for the next midnight")
    func timelineEntries() {
        let dates = TimelinePlanner.entryDates(from: Fixture.now, calendar: Fixture.calendar)
        #expect(dates == [Fixture.now, Fixture.day(1)])
    }

    @Test("The midnight entry is tomorrow even one second before midnight")
    func timelineNearMidnight() {
        let almostMidnight = Fixture.day(1).addingTimeInterval(-1)
        let dates = TimelinePlanner.entryDates(from: almostMidnight, calendar: Fixture.calendar)
        #expect(dates == [almostMidnight, Fixture.day(1)])
    }

    @Test("An open task with a future reminder is scheduled")
    func schedulesFutureReminder() {
        let date = Fixture.time(0, hour: 15)
        #expect(ReminderPlanner.action(isCompleted: false, reminderDate: date, now: Fixture.now) == .schedule(date))
    }

    @Test("Completed tasks, past reminders and tasks without a reminder are cancelled")
    func cancels() {
        let future = Fixture.time(0, hour: 15)
        let past = Fixture.time(0, hour: 9)
        #expect(ReminderPlanner.action(isCompleted: true, reminderDate: future, now: Fixture.now) == .cancel)
        #expect(ReminderPlanner.action(isCompleted: false, reminderDate: past, now: Fixture.now) == .cancel)
        #expect(ReminderPlanner.action(isCompleted: false, reminderDate: Fixture.now, now: Fixture.now) == .cancel)
        #expect(ReminderPlanner.action(isCompleted: false, reminderDate: nil, now: Fixture.now) == .cancel)
    }

    @Test("Snoozing moves a reminder one hour ahead")
    func snooze() {
        #expect(ReminderPlanner.snoozeDate(from: Fixture.now) == Fixture.time(0, hour: 11))
    }

    @Test("Later work for the same task supersedes earlier work")
    func supersedingTokens() {
        var tokens = SupersedingTokens<String>()
        let schedule = tokens.begin("task")
        #expect(tokens.isCurrent(schedule, for: "task"))

        // The task is completed before the schedule got its turn.
        let cancel = tokens.begin("task")
        #expect(!tokens.isCurrent(schedule, for: "task"))
        #expect(tokens.isCurrent(cancel, for: "task"))
    }

    @Test("Work for one task does not supersede work for another")
    func supersedingTokensAreIndependentPerKey() {
        var tokens = SupersedingTokens<String>()
        let first = tokens.begin("a")
        _ = tokens.begin("b")
        #expect(tokens.isCurrent(first, for: "a"))
        #expect(!tokens.isCurrent(first, for: "never-started"))
    }
}

@Suite("Drafts")
struct TodoDraftTests {
    private let now = Fixture.time(0, hour: 10, minute: 20)
    private let calendar = Fixture.calendar

    @Test("A new task started from Do Today is due today")
    func todayDefaults() {
        let draft = TodoDraft(defaultsFor: .smart(.today), now: now, calendar: calendar)
        #expect(draft.resolvedDueDate(calendar: calendar) == Fixture.day(0))
        #expect(draft.resolvedReminderDate == nil)
        #expect(!draft.isStarred)
    }

    @Test("A new task started from Starred is starred")
    func starredDefaults() {
        let draft = TodoDraft(defaultsFor: .smart(.starred), now: now, calendar: calendar)
        #expect(draft.isStarred)
        #expect(draft.resolvedDueDate(calendar: calendar) == nil)
    }

    @Test("A new task started from Reminders reminds at the next full hour")
    func reminderDefaults() {
        let draft = TodoDraft(defaultsFor: .smart(.reminders), now: now, calendar: calendar)
        #expect(draft.resolvedReminderDate == Fixture.time(0, hour: 11))
    }

    @Test("A new task started from a custom list belongs to it")
    func customListDefaults() {
        let id = UUID()
        #expect(TodoDraft(defaultsFor: .custom(id), now: now, calendar: calendar).listID == id)
    }

    @Test("A new task started from Tasks, or from nowhere, has no extras", arguments: [ListSource.smart(.all), nil])
    func plainDefaults(source: ListSource?) {
        let draft = TodoDraft(defaultsFor: source, now: now, calendar: calendar)
        #expect(draft.resolvedDueDate(calendar: calendar) == nil)
        #expect(draft.resolvedReminderDate == nil)
        #expect(!draft.isStarred)
        #expect(draft.listID == nil)
    }

    @Test("A draft is valid only with a non-blank title")
    func validity() {
        var draft = TodoDraft(now: now, calendar: calendar)
        #expect(!draft.isValid)
        draft.title = "   "
        #expect(!draft.isValid)
        draft.title = " Call mum "
        #expect(draft.isValid)
        #expect(draft.trimmedTitle == "Call mum")
    }

    @Test("A draft made from a task carries the task's values")
    func fromItem() {
        let item = TodoItem(
            title: "Existing", notes: "n", dueDate: Fixture.day(2), reminderDate: Fixture.time(2, hour: 8),
            isStarred: true, priority: .high)
        let draft = TodoDraft(item: item, now: now, calendar: calendar)

        #expect(draft.title == "Existing")
        #expect(draft.notes == "n")
        #expect(draft.resolvedDueDate(calendar: calendar) == Fixture.day(2))
        #expect(draft.resolvedReminderDate == Fixture.time(2, hour: 8))
        #expect(draft.isStarred)
        #expect(draft.priority == .high)
    }
}

@Suite("Hex colours")
struct HexColorTests {
    @Test("Six digits, with or without #")
    func sixDigits() throws {
        let color = try #require(HexColor("#026C47"))
        #expect(color.red == 2.0 / 255)
        #expect(color.green == 108.0 / 255)
        #expect(color.blue == 71.0 / 255)
        #expect(color.alpha == 1)
        #expect(HexColor("026c47") == color)
    }

    @Test("Three digits are shorthand for six")
    func threeDigits() {
        #expect(HexColor("#0AF") == HexColor("#00AAFF"))
    }

    @Test("Eight digits carry alpha last")
    func eightDigits() throws {
        let color = try #require(HexColor("#FF000080"))
        #expect(color.red == 1)
        #expect(color.green == 0)
        #expect(color.alpha == 128.0 / 255)
    }

    @Test("Surrounding whitespace is ignored")
    func whitespace() {
        #expect(HexColor("  #FFFFFF\n") == HexColor("FFFFFF"))
    }

    @Test("Other strings are not colours", arguments: ["", "#", "#12", "#1234", "#12345", "#1234567", "#GGGGGG", "red", "#-12345", "+12345"])
    func rejects(string: String) {
        #expect(HexColor(string) == nil)
    }
}

@Suite("Priority")
struct PriorityTests {
    @Test("Priorities order from none to high")
    func ordering() {
        #expect(Priority.allCases.sorted() == [.none, .low, .medium, .high])
        #expect(Priority.high > .medium)
    }

    @Test("Markers grow with priority")
    func markers() {
        #expect(Priority.allCases.map(\.marker) == ["", "!", "!!", "!!!"])
    }

    @Test("An unknown stored value reads as no priority")
    func unknownRawValue() {
        let item = TodoItem(title: "A")
        item.priorityRaw = 99
        #expect(item.priority == .none)
    }
}

@Suite("Shared state")
struct SharedStateTests {
    private func makeState() -> SharedState {
        let suite = "WidgetFactoryTests-\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defaults.removePersistentDomain(forName: suite)
        return SharedState(defaults: defaults)
    }

    @Test("The change token starts at zero and moves when the store is marked changed")
    func changeToken() {
        let state = makeState()
        #expect(state.changeToken == 0)
        state.markStoreChanged(at: Fixture.now)
        #expect(state.changeToken == Fixture.now.timeIntervalSinceReferenceDate)
    }

    @Test("A requested destination is handed over once")
    func pendingNavigation() {
        let state = makeState()
        #expect(state.takePendingNavigation() == nil)

        state.requestNavigation(to: .list(.smart(.today)))
        #expect(state.takePendingNavigation() == .list(.smart(.today)))
        #expect(state.takePendingNavigation() == nil)
    }

    @Test("A newer request replaces an older one")
    func latestRequestWins() {
        let state = makeState()
        state.requestNavigation(to: .newItem)
        state.requestNavigation(to: .list(.smart(.starred)))
        #expect(state.takePendingNavigation() == .list(.smart(.starred)))
    }
}
