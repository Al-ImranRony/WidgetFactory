import AppIntents
import WidgetFactoryCore

/// A task as Shortcuts and Siri see it.
struct TodoEntity: AppEntity, Hashable {
    static let typeDisplayRepresentation = TypeDisplayRepresentation(name: "Task")
    static let defaultQuery = TodoEntityQuery()

    let id: UUID
    let title: String
    let isCompleted: Bool

    init(_ item: TodoItem) {
        id = item.id
        title = item.title
        isCompleted = item.isCompleted
    }

    var displayRepresentation: DisplayRepresentation {
        DisplayRepresentation(
            title: "\(title)",
            subtitle: isCompleted ? "Completed" : nil,
            image: .init(systemName: isCompleted ? "checkmark.circle.fill" : "circle")
        )
    }
}

struct TodoEntityQuery: EntityStringQuery {
    /// How many tasks Shortcuts offers before the user starts typing.
    private static let suggestionLimit = 20

    @MainActor
    func entities(for identifiers: [UUID]) async throws -> [TodoEntity] {
        let repository = TodoRepository(context: TodoStore.operationContext())
        return try identifiers.compactMap { try repository.item(id: $0).map(TodoEntity.init) }
    }

    @MainActor
    func entities(matching string: String) async throws -> [TodoEntity] {
        try openItems()
            .filter { $0.title.localizedCaseInsensitiveContains(string) }
            .map(TodoEntity.init)
    }

    @MainActor
    func suggestedEntities() async throws -> [TodoEntity] {
        try openItems().prefix(Self.suggestionLimit).map(TodoEntity.init)
    }

    @MainActor
    private func openItems() throws -> [TodoItem] {
        try TodoRepository(context: TodoStore.operationContext()).items(in: .smart(.all))
    }
}
