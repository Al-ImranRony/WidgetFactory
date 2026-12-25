import Foundation
import SwiftData
import Testing
import WidgetFactoryCore
@testable import WidgetFactory

/// Parent of every app-level suite.
///
/// App Intents find the store through `TodoStore.uiContext`, which is process-wide, and each
/// test environment points it at its own store. Running the suites one after another keeps a
/// test from seeing another test's store.
@MainActor
@Suite("App", .serialized)
struct AppTests {}

extension AppTests {
@MainActor
@Suite("App model")
struct AppModelTests {
    // MARK: - Changes made outside the app

    @Test("A task ticked by the widget extension shows as done after the app refreshes")
    func picksUpExternalChange() throws {
        let environment = try TestEnvironment(onDisk: true)
        let model = environment.model

        let item = try #require(model.add(environment.draft("Write tests")))
        let id = item.id
        #expect(try model.repository.item(id: id)?.isCompleted == false)

        // The widget extension is another process: its own container on the same file.
        let widgetContainer = try TodoStore.makeContainer(inMemory: false, groupContainerURL: environment.directory)
        let widgetRepository = TodoRepository(context: ModelContext(widgetContainer))
        try widgetRepository.setCompleted(try #require(try widgetRepository.item(id: id)), true)
        environment.sharedState.markStoreChanged()

        let generation = model.storeGeneration
        model.refreshIfStoreChangedExternally()

        #expect(model.storeGeneration == generation + 1)
        #expect(try model.repository.item(id: id)?.isCompleted == true)
    }

    @Test("Refreshing does nothing when no extension has touched the store")
    func noRefreshWithoutExternalChange() throws {
        let environment = try TestEnvironment()
        let generation = environment.model.storeGeneration
        environment.model.refreshIfStoreChangedExternally()
        #expect(environment.model.storeGeneration == generation)
    }

    @Test("A refresh waits while a sheet is open, then goes ahead")
    func refreshWaitsForSheet() throws {
        let environment = try TestEnvironment()
        let generation = environment.model.storeGeneration
        environment.sharedState.markStoreChanged()

        environment.model.refreshIfStoreChangedExternally(isEditing: true)
        #expect(environment.model.storeGeneration == generation)

        environment.model.refreshIfStoreChangedExternally()
        #expect(environment.model.storeGeneration == generation + 1)
    }

    @Test("One external change is picked up once")
    func refreshesOncePerChange() throws {
        let environment = try TestEnvironment()
        environment.sharedState.markStoreChanged()
        environment.model.refreshIfStoreChangedExternally()
        let generation = environment.model.storeGeneration

        environment.model.refreshIfStoreChangedExternally()
        #expect(environment.model.storeGeneration == generation)
    }

    // MARK: - Tasks

    @Test("A quick-added task lands in the list it was typed into")
    func quickAdd() throws {
        let environment = try TestEnvironment()
        let model = environment.model
        model.addList(name: "Work", symbol: "briefcase.fill", colorHex: "#0C2965")
        let work = try #require(try model.repository.lists().first)

        model.quickAdd(title: "Due today", in: .smart(.today))
        model.quickAdd(title: "Starred", in: .smart(.starred))
        model.quickAdd(title: "In work", in: .custom(work.id))

        #expect(try model.repository.items(in: .smart(.today)).map(\.title) == ["Due today"])
        #expect(try model.repository.items(in: .smart(.starred)).map(\.title) == ["Starred"])
        #expect(try model.repository.items(in: .custom(work.id)).map(\.title) == ["In work"])
    }

    @Test("A blank title is reported instead of stored")
    func blankTitleShowsError() throws {
        let environment = try TestEnvironment()
        #expect(environment.model.add(environment.draft("   ")) == nil)
        #expect(environment.model.errorMessage == TodoError.emptyTitle.errorDescription)
        #expect(try environment.model.repository.allItems().isEmpty)
    }

    // MARK: - Reminders

    @Test("Saving a task reconciles its reminder; completing it does so again")
    func reconcilesReminders() throws {
        let environment = try TestEnvironment()
        let reminderDate = Date.now.addingTimeInterval(3600)
        var draft = environment.draft("Call the bank")
        draft.hasReminder = true
        draft.reminderDate = reminderDate

        let item = try #require(environment.model.add(draft))
        environment.model.toggle(item)

        #expect(environment.reminders.calls == [
            .reconcile(id: item.id, isCompleted: false, reminderDate: reminderDate, mayAskPermission: true),
            .reconcile(id: item.id, isCompleted: true, reminderDate: reminderDate, mayAskPermission: true),
        ])
    }

    @Test("Catching up after a widget changed the store never asks for notification permission")
    func externalRefreshDoesNotAskPermission() throws {
        let environment = try TestEnvironment()
        let reminderDate = Date.now.addingTimeInterval(3600)
        var draft = environment.draft("Call the bank")
        draft.hasReminder = true
        draft.reminderDate = reminderDate
        let item = try #require(environment.model.add(draft))
        let id = item.id
        let callsBefore = environment.reminders.calls.count

        environment.sharedState.markStoreChanged()
        environment.model.refreshIfStoreChangedExternally()

        let housekeeping = Array(environment.reminders.calls.dropFirst(callsBefore))
        #expect(housekeeping == [
            .reconcile(id: id, isCompleted: false, reminderDate: reminderDate, mayAskPermission: false)
        ])
    }

    @Test("Launching reconciles reminders for tasks a widget completed while the app was not running")
    func launchReconcilesReminders() throws {
        let environment = try TestEnvironment(startsModel: false)
        let reminderDate = Date.now.addingTimeInterval(3600)
        let item = try environment.model.repository.addItem(title: "Call the bank", reminderDate: reminderDate)
        // What the widget extension would have done, with no app process to notice.
        try environment.model.repository.setCompleted(item, true)
        try environment.model.repository.addItem(title: "No reminder")

        environment.model.start(router: environment.router)

        #expect(environment.reminders.calls == [
            .reconcile(id: item.id, isCompleted: true, reminderDate: reminderDate, mayAskPermission: false)
        ])
    }

    @Test("Deleting completed tasks cancels their reminders")
    func clearCompletedCancelsReminders() throws {
        let environment = try TestEnvironment()
        let done = try #require(environment.model.add(environment.draft("Done")))
        environment.model.add(environment.draft("Open"))
        environment.model.toggle(done)
        let doneID = done.id

        #expect(environment.model.clearCompleted() == 1)
        #expect(environment.reminders.calls.last == .cancel(id: doneID))
        #expect(try environment.model.repository.allItems().map(\.title) == ["Open"])
    }

    @Test("Deleting a task cancels its reminder")
    func deleteCancelsReminder() throws {
        let environment = try TestEnvironment()
        let item = try #require(environment.model.add(environment.draft("A")))
        let id = item.id
        environment.model.delete(item)
        #expect(environment.reminders.calls.last == .cancel(id: id))
    }

    @Test("Deleting a list cancels the reminders of every task in it")
    func deleteListCancelsReminders() throws {
        let environment = try TestEnvironment()
        let model = environment.model
        model.addList(name: "Work", symbol: "briefcase.fill", colorHex: "#0C2965")
        let work = try #require(try model.repository.lists().first)
        model.quickAdd(title: "One", in: .custom(work.id))
        model.quickAdd(title: "Two", in: .custom(work.id))
        let ids = Set(try model.repository.allItems().map(\.id))

        model.deleteList(work)

        let cancelled = Set(environment.reminders.calls.compactMap { call -> UUID? in
            if case .cancel(let id) = call { id } else { nil }
        })
        #expect(cancelled == ids)
        #expect(try model.repository.allItems().isEmpty)
    }

    @Test("Mark Done on a notification completes the task")
    func notificationMarkDone() throws {
        let environment = try TestEnvironment()
        let item = try #require(environment.model.add(environment.draft("A")))
        environment.reminders.simulate(.markDone(item.id))
        #expect(item.isCompleted)
    }

    @Test("Snooze on a notification moves the reminder about an hour ahead")
    func notificationSnooze() throws {
        let environment = try TestEnvironment()
        let item = try #require(environment.model.add(environment.draft("A")))
        environment.reminders.simulate(.snooze(item.id))

        let reminder = try #require(item.reminderDate)
        #expect(abs(reminder.timeIntervalSinceNow - ReminderPlanner.snoozeInterval) < 5)
    }

    @Test("Tapping a notification opens its task")
    func notificationOpen() throws {
        let environment = try TestEnvironment()
        let item = try #require(environment.model.add(environment.draft("A")))
        environment.reminders.simulate(.open(item.id))
        #expect(environment.router.sheet == .editItem(item.id))
    }

    @Test("Deleting a task ends the focus session running on it")
    func deleteEndsFocusSession() throws {
        let environment = try TestEnvironment()
        let item = try #require(environment.model.add(environment.draft("Deep work")))
        environment.model.startFocus(on: item, minutes: 25)
        #expect(environment.model.focus.session != nil)
        let dismissalsBefore = environment.focusPresenter.dismissCount

        environment.model.delete(item)

        #expect(environment.model.focus.session == nil)
        #expect(environment.focusPresenter.dismissCount == dismissalsBefore + 1)
    }

    @Test("Deleting another task leaves the focus session alone")
    func deleteKeepsUnrelatedFocusSession() throws {
        let environment = try TestEnvironment()
        let focused = try #require(environment.model.add(environment.draft("Deep work")))
        let other = try #require(environment.model.add(environment.draft("Other")))
        environment.model.startFocus(on: focused, minutes: 25)

        environment.model.delete(other)
        #expect(environment.model.focus.session?.itemID == focused.id)
    }

    @Test("A change of day is announced to the views")
    func dayChange() throws {
        let environment = try TestEnvironment()
        let stamp = environment.model.dayStamp
        environment.model.dayDidChange()
        #expect(environment.model.dayStamp == stamp + 1)
    }

    // MARK: - Deep links

    @Test("A link to a deleted task is ignored")
    func ignoresDeadLinks() throws {
        let environment = try TestEnvironment()
        environment.model.open(.item(UUID()), router: environment.router)
        environment.model.open(.focus(UUID()), router: environment.router)
        environment.model.open(.list(.custom(UUID())), router: environment.router)

        #expect(environment.router.sheet == nil)
        #expect(environment.router.path.isEmpty)
    }

    @Test("Navigation requested by an App Intent is followed once")
    func pendingNavigation() throws {
        let environment = try TestEnvironment()
        environment.sharedState.requestNavigation(to: .list(.smart(.starred)))

        environment.model.consumePendingNavigation(router: environment.router)
        #expect(environment.router.path == [.smart(.starred)])

        environment.router.path = []
        environment.model.consumePendingNavigation(router: environment.router)
        #expect(environment.router.path.isEmpty)
    }

    // MARK: - Focus sessions

    @Test("Ending a focus session credits the time and can complete the task")
    func endFocus() throws {
        let environment = try TestEnvironment()
        let model = environment.model
        let item = try #require(model.add(environment.draft("Deep work")))

        let start = Date.now.addingTimeInterval(-600)
        model.focus.start(itemID: item.id, title: item.title, colorHex: "#026C47", minutes: 25, now: start)
        #expect(environment.focusPresenter.presented.count == 1)

        model.endFocus(markDone: true)

        #expect(model.focus.session == nil)
        #expect(environment.focusPresenter.dismissCount == 1)
        #expect((598...602).contains(item.focusSeconds))
        #expect(item.isCompleted)
    }

    @Test("Starting a session on another task keeps the time spent on the first")
    func switchingFocusCreditsTheFirstTask() throws {
        let environment = try TestEnvironment()
        let model = environment.model
        let first = try #require(model.add(environment.draft("First")))
        let second = try #require(model.add(environment.draft("Second")))

        model.focus.start(
            itemID: first.id, title: first.title, colorHex: "#026C47", minutes: 25,
            now: Date.now.addingTimeInterval(-600))
        model.startFocus(on: second, minutes: 25)

        #expect((598...602).contains(first.focusSeconds))
        #expect(!first.isCompleted)
        #expect(model.focus.session?.itemID == second.id)
    }

    @Test("A session whose time ran out while the app was away is credited at launch")
    func expiredSessionIsCreditedAtLaunch() throws {
        let environment = try TestEnvironment(startsModel: false)
        let model = environment.model
        let item = try model.repository.addItem(title: "Deep work")
        model.focus.start(
            itemID: item.id, title: item.title, colorHex: "#026C47", minutes: 15,
            now: Date.now.addingTimeInterval(-3600))

        model.start(router: environment.router)

        #expect(model.focus.session == nil)
        #expect(item.focusSeconds == 15 * 60)
        #expect(!item.isCompleted)
    }

    @Test("Ending when no session is running changes nothing")
    func endFocusWithoutSession() throws {
        let environment = try TestEnvironment()
        let item = try #require(environment.model.add(environment.draft("A")))
        environment.model.endFocus(markDone: true)
        #expect(!item.isCompleted)
        #expect(item.focusSeconds == 0)
    }

    // MARK: - Sample import

    private static let page = """
        {"todos":[{"id":1,"todo":"Do something nice","completed":false,"userId":1},
                  {"id":2,"todo":"Memorize a poem","completed":true,"userId":2}]}
        """

    @Test("Importing adds the sample tasks once")
    func importSamples() async throws {
        let environment = try TestEnvironment()
        let api = TodoAPI(client: StubHTTPClient(body: Self.page))

        #expect(await environment.model.importSamples(using: api) == .success(2))
        #expect(await environment.model.importSamples(using: api) == .success(0))
        #expect(try environment.model.repository.allItems().count == 2)
    }

    @Test("A failed import reports the error and leaves existing tasks alone")
    func importFailure() async throws {
        let environment = try TestEnvironment()
        environment.model.add(environment.draft("Mine"))

        let offline = TodoAPI(client: StubHTTPClient(failure: URLError(.notConnectedToInternet)))
        #expect(await environment.model.importSamples(using: offline) == .failure(.transport))

        let broken = TodoAPI(client: StubHTTPClient(status: 500))
        #expect(await environment.model.importSamples(using: broken) == .failure(.badStatus(500)))

        #expect(try environment.model.repository.allItems().map(\.title) == ["Mine"])
    }
}

}

extension AppTests {
@MainActor
@Suite("Router")
struct AppRouterTests {
    @Test("Links map to the right destination")
    func destinations() {
        let router = AppRouter()
        let id = UUID()

        router.open(.item(id))
        #expect(router.sheet == .editItem(id))

        router.open(.focus(id))
        #expect(router.sheet == .focus(id))

        router.open(.list(.smart(.today)))
        #expect(router.sheet == nil)
        #expect(router.path == [.smart(.today)])
    }

    @Test("A new task started while a list is open goes into that list")
    func newItemUsesCurrentList() {
        let router = AppRouter()
        router.open(.newItem)
        #expect(router.sheet == .newItem(nil))

        let listID = UUID()
        router.path = [.custom(listID)]
        router.open(.newItem)
        #expect(router.sheet == .newItem(.custom(listID)))
    }

    @Test("Opening a list replaces the stack instead of piling onto it")
    func listReplacesPath() {
        let router = AppRouter()
        router.path = [.smart(.all)]
        router.open(.list(.smart(.starred)))
        #expect(router.path == [.smart(.starred)])
    }
}

}

extension AppTests {
@MainActor
@Suite("Focus sessions")
struct FocusSessionTests {
    private let start = Date(timeIntervalSinceReferenceDate: 0)

    private func session(minutes: Int = 25) -> FocusSessionController.Session {
        FocusSessionController.Session(
            itemID: UUID(), title: "A", startedAt: start,
            endsAt: start.addingTimeInterval(TimeInterval(minutes) * 60))
    }

    @Test("Progress runs from 0 to 1 and stays within bounds")
    func progress() {
        let session = session(minutes: 10)
        #expect(session.progress(at: start.addingTimeInterval(-30)) == 0)
        #expect(session.progress(at: start) == 0)
        #expect(session.progress(at: start.addingTimeInterval(300)) == 0.5)
        #expect(session.progress(at: start.addingTimeInterval(600)) == 1)
        #expect(session.progress(at: start.addingTimeInterval(9000)) == 1)
    }

    @Test("Remaining time never goes below zero")
    func remaining() {
        let session = session(minutes: 10)
        #expect(session.remaining(at: start) == 600)
        #expect(session.remaining(at: start.addingTimeInterval(599)) == 1)
        #expect(session.remaining(at: start.addingTimeInterval(700)) == 0)
        #expect(!session.isOver(at: start.addingTimeInterval(599)))
        #expect(session.isOver(at: start.addingTimeInterval(600)))
    }

    @Test("A session left running past its end is credited its planned length, not more")
    func elapsedIsCapped() {
        let controller = FocusSessionController(
            presenter: RecordingFocusPresenter(), defaults: TestEnvironment.isolatedDefaults())
        let id = UUID()
        controller.start(itemID: id, title: "A", colorHex: "#000000", minutes: 15, now: start)

        let outcome = controller.finish(now: start.addingTimeInterval(3 * 3600))
        #expect(outcome == FocusSessionController.Outcome(itemID: id, elapsedSeconds: 15 * 60))
        #expect(controller.finish() == nil)
    }

    @Test("Starting a second session replaces the first")
    func restart() {
        let presenter = RecordingFocusPresenter()
        let controller = FocusSessionController(presenter: presenter, defaults: TestEnvironment.isolatedDefaults())
        let second = UUID()
        controller.start(itemID: UUID(), title: "A", colorHex: "#000000", minutes: 15, now: start)
        controller.start(itemID: second, title: "B", colorHex: "#000000", minutes: 25, now: start)

        #expect(controller.session?.itemID == second)
        #expect(presenter.presented.count == 2)
    }

    @Test("A session whose Live Activity outlived the app is picked back up")
    func restore() {
        let presenter = RecordingFocusPresenter()
        let leftover = session()
        presenter.leftoverSession = leftover

        let controller = FocusSessionController(presenter: presenter, defaults: TestEnvironment.isolatedDefaults())
        controller.restore()
        #expect(controller.session == leftover)
    }

    @Test("A running session survives the app being terminated, with or without a Live Activity")
    func sessionIsPersisted() {
        let defaults = TestEnvironment.isolatedDefaults()
        let id = UUID()
        let first = FocusSessionController(presenter: RecordingFocusPresenter(), defaults: defaults)
        first.start(itemID: id, title: "A", colorHex: "#000000", minutes: 25, now: start)

        // A new process: nothing in memory, and no Live Activity to restore from.
        let relaunched = FocusSessionController(presenter: RecordingFocusPresenter(), defaults: defaults)
        relaunched.restore()
        #expect(relaunched.session == first.session)

        _ = relaunched.finish(now: start.addingTimeInterval(60))
        let afterFinish = FocusSessionController(presenter: RecordingFocusPresenter(), defaults: defaults)
        afterFinish.restore()
        #expect(afterFinish.session == nil)
    }

    @Test("Finishing clears a leftover Live Activity even when no session is known")
    func finishDismissesLeftovers() {
        let presenter = RecordingFocusPresenter()
        let controller = FocusSessionController(presenter: presenter, defaults: TestEnvironment.isolatedDefaults())

        #expect(controller.finish() == nil)
        #expect(presenter.dismissCount == 1)
    }
}

}

extension AppTests {
@Suite("Wording")
struct WordingTests {
    @Test("The list-deletion warning counts the tasks that go with it")
    func listDeletion() {
        #expect(ListDeletion.message(taskCount: 0) == "This list is empty.")
        #expect(ListDeletion.message(taskCount: 1) == "The task in this list will be deleted too.")
        #expect(ListDeletion.message(taskCount: 4) == "The 4 tasks in this list will be deleted too.")
    }
}
}
