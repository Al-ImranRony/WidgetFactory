import AppIntents
import WidgetFactoryCore

/// A list as Shortcuts and the widget configuration screen see it. Covers both the built-in smart
/// lists and the user's own.
struct ListEntity: AppEntity, Hashable {
    static let typeDisplayRepresentation = TypeDisplayRepresentation(name: "List")
    static let defaultQuery = ListEntityQuery()

    /// `ListSource.rawID`.
    let id: String
    let name: String
    let symbol: String

    init(_ descriptor: ListDescriptor) {
        id = descriptor.source.rawID
        name = descriptor.title
        symbol = descriptor.symbol
    }

    var source: ListSource? {
        ListSource(rawID: id)
    }

    var displayRepresentation: DisplayRepresentation {
        DisplayRepresentation(title: "\(name)", image: .init(systemName: symbol))
    }

    static let today = ListEntity(ListDescriptor(.today))
}

struct ListEntityQuery: EntityQuery {
    @MainActor
    func entities(for identifiers: [String]) async throws -> [ListEntity] {
        let repository = TodoRepository(context: TodoStore.operationContext())
        return identifiers.compactMap { identifier in
            guard
                let source = ListSource(rawID: identifier),
                let descriptor = try? repository.descriptor(for: source)
            else { return nil }
            return ListEntity(descriptor)
        }
    }

    @MainActor
    func suggestedEntities() async throws -> [ListEntity] {
        let repository = TodoRepository(context: TodoStore.operationContext())
        let smart = SmartList.allCases.map(ListDescriptor.init)
        let custom = try repository.lists().map(ListDescriptor.init)
        return (smart + custom).map(ListEntity.init)
    }

    func defaultResult() async -> ListEntity? {
        .today
    }
}
