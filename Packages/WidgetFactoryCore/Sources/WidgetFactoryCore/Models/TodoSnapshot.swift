import Foundation

/// A value copy of a task.
///
/// `TodoItem` is a SwiftData model and must stay on the context that fetched it. Anything that
/// leaves that context — a widget timeline entry, an App Intent result, a notification — carries
/// a snapshot instead.
public struct TodoSnapshot: Identifiable, Hashable, Codable, Sendable {
    public let id: UUID
    public let title: String
    public let isCompleted: Bool
    public let dueDate: Date?
    public let isStarred: Bool
    public let priority: Priority
    public let listName: String?
    public let listColorHex: String?

    public init(
        id: UUID = UUID(),
        title: String,
        isCompleted: Bool = false,
        dueDate: Date? = nil,
        isStarred: Bool = false,
        priority: Priority = .none,
        listName: String? = nil,
        listColorHex: String? = nil
    ) {
        self.id = id
        self.title = title
        self.isCompleted = isCompleted
        self.dueDate = dueDate
        self.isStarred = isStarred
        self.priority = priority
        self.listName = listName
        self.listColorHex = listColorHex
    }

    public init(_ item: TodoItem) {
        self.init(
            id: item.id,
            title: item.title,
            isCompleted: item.isCompleted,
            dueDate: item.dueDate,
            isStarred: item.isStarred,
            priority: item.priority,
            listName: item.list?.name,
            listColorHex: item.list?.colorHex
        )
    }
}
