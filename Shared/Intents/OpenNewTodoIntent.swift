import AppIntents
import WidgetFactoryCore

/// Opens the app on the new-task sheet. Used by the Control Center button.
struct OpenNewTodoIntent: AppIntent {
    static let title: LocalizedStringResource = "New Task"
    static let description = IntentDescription("Opens WidgetFactory ready to add a task.")
    static let openAppWhenRun = true

    @MainActor
    func perform() async throws -> some IntentResult {
        SharedState.shared.requestNavigation(to: .newItem)
        return .result()
    }
}
