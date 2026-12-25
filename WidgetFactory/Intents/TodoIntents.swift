import AppIntents
import WidgetFactoryCore
import WidgetKit

/// Adds a task without opening the app. "Add a task in WidgetFactory."
struct AddTodoIntent: AppIntent {
    static let title: LocalizedStringResource = "Add Task"
    static let description = IntentDescription("Adds a task to one of your lists.")

    @Parameter(title: "Title", requestValueDialog: "What do you need to do?")
    var taskTitle: String

    @Parameter(title: "Due Date")
    var dueDate: Date?

    @Parameter(title: "List")
    var list: ListEntity?

    static var parameterSummary: some ParameterSummary {
        Summary("Add \(\.$taskTitle) to \(\.$list)") {
            \.$dueDate
        }
    }

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog & ReturnsValue<TodoEntity> {
        // Starting from the chosen list's defaults means "add to Starred" stars the task, exactly
        // as typing it into that list in the app would.
        var draft = TodoDraft(defaultsFor: list?.source)
        draft.title = taskTitle
        if let dueDate {
            draft.hasDueDate = true
            draft.dueDate = dueDate
        }
        guard draft.isValid else {
            throw $taskTitle.needsValueError("What do you need to do?")
        }

        let item = try TodoRepository(context: TodoStore.operationContext()).addItem(from: draft)
        IntentSupport.storeDidChange()
        return .result(value: TodoEntity(item), dialog: "Added “\(item.title)”.")
    }
}

/// Ticks a task off. "Complete a task in WidgetFactory."
struct CompleteTodoIntent: AppIntent {
    static let title: LocalizedStringResource = "Complete Task"
    static let description = IntentDescription("Marks a task as done.")

    @Parameter(title: "Task")
    var task: TodoEntity

    static var parameterSummary: some ParameterSummary {
        Summary("Complete \(\.$task)")
    }

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog {
        let repository = TodoRepository(context: TodoStore.operationContext())
        guard let item = try repository.item(id: task.id) else {
            return .result(dialog: "That task no longer exists.")
        }
        try repository.setCompleted(item, true)
        IntentSupport.storeDidChange()
        return .result(dialog: "Done: “\(item.title)”.")
    }
}

/// Opens the app on a list. "Open Do Today in WidgetFactory."
struct OpenListIntent: AppIntent {
    static let title: LocalizedStringResource = "Open List"
    static let description = IntentDescription("Opens one of your lists.")
    static let openAppWhenRun = true

    @Parameter(title: "List")
    var list: ListEntity

    static var parameterSummary: some ParameterSummary {
        Summary("Open \(\.$list)")
    }

    @MainActor
    func perform() async throws -> some IntentResult {
        if let source = list.source {
            SharedState.shared.requestNavigation(to: .list(source))
        }
        return .result()
    }
}

@MainActor
enum IntentSupport {
    /// What every intent that changes the store does afterwards.
    static func storeDidChange() {
        AppBridge.storeDidChange?()
        WidgetCenter.shared.reloadAllTimelines()
    }
}

/// The shortcuts available in Spotlight, Siri and the Shortcuts app without any setup.
struct WidgetFactoryShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(
            intent: AddTodoIntent(),
            phrases: [
                "Add a task in \(.applicationName)",
                "New \(.applicationName) task",
            ],
            shortTitle: "Add Task",
            systemImageName: "plus.circle"
        )
        AppShortcut(
            intent: CompleteTodoIntent(),
            phrases: [
                "Complete a task in \(.applicationName)",
                "Finish a \(.applicationName) task",
            ],
            shortTitle: "Complete Task",
            systemImageName: "checkmark.circle"
        )
        AppShortcut(
            intent: OpenListIntent(),
            phrases: [
                "Open \(\.$list) in \(.applicationName)",
                "Show \(\.$list) in \(.applicationName)",
            ],
            shortTitle: "Open List",
            systemImageName: "list.bullet"
        )
    }

    static let shortcutTileColor: ShortcutTileColor = .purple
}
