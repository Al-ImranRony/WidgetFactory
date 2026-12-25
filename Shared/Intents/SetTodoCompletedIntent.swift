import AppIntents
import WidgetFactoryCore
import WidgetKit

/// Completes a task, or re-opens it. This is what the check boxes in the widgets run.
///
/// The intent carries the state to move to rather than "flip it". A second tap that lands before
/// the widget has redrawn then asks for the same state again and changes nothing, instead of
/// undoing the first.
struct SetTodoCompletedIntent: AppIntent {
    static let title: LocalizedStringResource = "Set Task Completed"
    static let description = IntentDescription("Marks a task as done, or re-opens it.")
    static let isDiscoverable = false

    @Parameter(title: "Task ID")
    var itemID: String

    @Parameter(title: "Completed", default: true)
    var isCompleted: Bool

    init() {}

    init(itemID: UUID, isCompleted: Bool) {
        self.itemID = itemID.uuidString
        self.isCompleted = isCompleted
    }

    @MainActor
    func perform() async throws -> some IntentResult {
        let repository = TodoRepository(context: TodoStore.operationContext())
        // A widget can be tapped after its task was deleted in the app; that is not an error.
        guard let id = UUID(uuidString: itemID), let item = try repository.item(id: id) else {
            return .result()
        }
        try repository.setCompleted(item, isCompleted)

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
