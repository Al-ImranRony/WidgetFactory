import AppIntents
import WidgetFactoryCore
import WidgetKit

/// Ticks a task off, or re-opens it. This is what the check boxes in the widgets run.
struct ToggleTodoIntent: AppIntent {
    static let title: LocalizedStringResource = "Toggle Task"
    static let description = IntentDescription("Marks a task as done, or re-opens it.")
    static let isDiscoverable = false

    @Parameter(title: "Task ID")
    var itemID: String

    init() {}

    init(itemID: UUID) {
        self.itemID = itemID.uuidString
    }

    @MainActor
    func perform() async throws -> some IntentResult {
        // A widget can be tapped after its task was deleted in the app; that is not an error.
        guard let id = UUID(uuidString: itemID) else { return .result() }

        let repository = TodoRepository(context: TodoStore.operationContext())
        try repository.toggleCompletion(id: id)

        if let storeDidChange = AppBridge.storeDidChange {
            storeDidChange()
        } else {
            // Running in the widget extension: leave a note for the app to re-read the store.
            SharedState.shared.markStoreChanged()
        }
        WidgetCenter.shared.reloadAllTimelines()
        return .result()
    }
}
