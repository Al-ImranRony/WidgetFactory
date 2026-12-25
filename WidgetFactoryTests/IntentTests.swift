import AppIntents
import Foundation
import Testing
import WidgetFactoryCore
@testable import WidgetFactory

extension AppTests {
/// The App Intents behind the widgets, Siri and Shortcuts, run directly against a test store.
@MainActor
@Suite("App Intents")
struct IntentTests {
    /// A test environment whose store is the one the intents will find.
    private func makeEnvironment() throws -> TestEnvironment {
        let environment = try TestEnvironment()
        TodoStore.uiContext = environment.model.context
        return environment
    }

    @Test("The widget's check box completes a task and re-opens it")
    func setCompleted() async throws {
        let environment = try makeEnvironment()
        let item = try #require(environment.model.add(environment.draft("A")))

        _ = try await SetTodoCompletedIntent(itemID: item.id, isCompleted: true).perform()
        #expect(item.isCompleted)

        _ = try await SetTodoCompletedIntent(itemID: item.id, isCompleted: false).perform()
        #expect(!item.isCompleted)
    }

    @Test("A second tap that asks for the same state does not undo the first")
    func repeatedTapIsIdempotent() async throws {
        let environment = try makeEnvironment()
        let item = try #require(environment.model.add(environment.draft("A")))

        // The widget draws its button from the entry it has; until it redraws, a second tap
        // carries the same request.
        _ = try await SetTodoCompletedIntent(itemID: item.id, isCompleted: true).perform()
        let completedAt = item.completedAt
        _ = try await SetTodoCompletedIntent(itemID: item.id, isCompleted: true).perform()

        #expect(item.isCompleted)
        #expect(item.completedAt == completedAt)
    }

    @Test("A task that no longer exists, or a malformed identifier, is not an error")
    func missingTask() async throws {
        let environment = try makeEnvironment()
        environment.model.add(environment.draft("Bystander"))

        _ = try await SetTodoCompletedIntent(itemID: UUID(), isCompleted: true).perform()

        let malformed = SetTodoCompletedIntent()
        malformed.itemID = "not-a-uuid"
        _ = try await malformed.perform()

        #expect(try environment.model.repository.allItems().allSatisfy { !$0.isCompleted })
    }

    @Test("Outside the app, the intent leaves a note so the app re-reads the store")
    func leavesChangeTokenWhenNotInTheApp() async throws {
        let environment = try makeEnvironment()
        let item = try #require(environment.model.add(environment.draft("A")))

        // The widget extension has no app model behind the bridge.
        let installed = AppBridge.storeDidChange
        AppBridge.storeDidChange = nil
        defer { AppBridge.storeDidChange = installed }

        let before = SharedState.shared.changeToken
        _ = try await SetTodoCompletedIntent(itemID: item.id, isCompleted: true).perform()

        #expect(SharedState.shared.changeToken > before)
    }

    @Test("Add Task stores the task with the chosen list's defaults")
    func add() async throws {
        let environment = try makeEnvironment()

        let intent = AddTodoIntent()
        intent.taskTitle = "  Renew passport "
        intent.list = ListEntity(ListDescriptor(.starred))
        let result = try await intent.perform()

        let item = try #require(try environment.model.repository.allItems().first)
        #expect(item.title == "Renew passport")
        #expect(item.isStarred)
        #expect(result.value?.id == item.id)
    }

    @Test("Add Task with a due date schedules the task for that day")
    func addWithDueDate() async throws {
        let environment = try makeEnvironment()
        let due = Date.now.addingTimeInterval(3 * 86_400)

        let intent = AddTodoIntent()
        intent.taskTitle = "Pay rent"
        intent.dueDate = due
        _ = try await intent.perform()

        let item = try #require(try environment.model.repository.allItems().first)
        #expect(item.dueDate == Calendar.current.startOfDay(for: due))
    }

    @Test("Add Task asks again for a blank title instead of storing it")
    func addBlank() async throws {
        let environment = try makeEnvironment()
        let intent = AddTodoIntent()
        intent.taskTitle = "   "

        await #expect(throws: (any Error).self) {
            _ = try await intent.perform()
        }
        #expect(try environment.model.repository.allItems().isEmpty)
    }

    @Test("Complete Task marks the chosen task as done")
    func complete() async throws {
        let environment = try makeEnvironment()
        let item = try #require(environment.model.add(environment.draft("A")))

        let intent = CompleteTodoIntent()
        intent.task = TodoEntity(item)
        _ = try await intent.perform()

        #expect(item.isCompleted)
    }

    @Test("The list picker offers the smart lists, then the user's lists")
    func listSuggestions() async throws {
        let environment = try makeEnvironment()
        environment.model.addList(name: "Work", symbol: "briefcase.fill", colorHex: "#0C2965")

        let names = try await ListEntityQuery().suggestedEntities().map(\.name)
        #expect(names == ["Do Today", "Starred", "Scheduled", "Reminders", "Tasks", "Work"])
    }

    @Test("A list that was deleted is dropped from a stored selection")
    func listLookup() async throws {
        let environment = try makeEnvironment()
        environment.model.addList(name: "Work", symbol: "briefcase.fill", colorHex: "#0C2965")
        let work = try #require(try environment.model.repository.lists().first)

        let identifiers = [ListSource.smart(.today).rawID, ListSource.custom(work.id).rawID, ListSource.custom(UUID()).rawID, "garbage"]
        let found = try await ListEntityQuery().entities(for: identifiers)
        #expect(found.map(\.name) == ["Do Today", "Work"])
        #expect(await ListEntityQuery().defaultResult() == .today)
    }

    @Test("The task picker searches open tasks by title")
    func taskSearch() async throws {
        let environment = try makeEnvironment()
        environment.model.add(environment.draft("Buy oat milk"))
        environment.model.add(environment.draft("Call the bank"))
        let done = try #require(environment.model.add(environment.draft("Buy stamps")))
        environment.model.toggle(done)

        let matches = try await TodoEntityQuery().entities(matching: "buy").map(\.title)
        #expect(matches == ["Buy oat milk"])
    }
}
}
