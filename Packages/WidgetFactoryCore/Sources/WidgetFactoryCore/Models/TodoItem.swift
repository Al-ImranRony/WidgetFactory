import Foundation
import SwiftData

/// One task. Persisted with SwiftData in the store the app and the widget share.
@Model
public final class TodoItem {
    #Index<TodoItem>([\.isCompleted], [\.dueDate])

    @Attribute(.unique) public var id: UUID
    public var title: String
    public var notes: String
    public var isCompleted: Bool
    /// When the task was ticked off. `nil` while it is open.
    public var completedAt: Date?
    public var createdAt: Date
    /// The day the task is due, stored as the start of that day.
    public var dueDate: Date?
    /// The moment a local notification should fire.
    public var reminderDate: Date?
    public var isStarred: Bool
    /// `Priority` stored as its raw value so it can be sorted and filtered in the store.
    public var priorityRaw: Int
    /// Total time spent on this task in focus sessions.
    public var focusSeconds: Int
    /// The identifier of the sample task this was imported from, used to avoid importing it twice.
    public var remoteID: Int?
    public var list: TodoList?

    public var priority: Priority {
        get { Priority(rawValue: priorityRaw) ?? .none }
        set { priorityRaw = newValue.rawValue }
    }

    /// Creates a task that is not yet in a list. Assign `list` after inserting the task into a
    /// context; `TodoRepository` does this for you.
    public init(
        id: UUID = UUID(),
        title: String,
        notes: String = "",
        isCompleted: Bool = false,
        completedAt: Date? = nil,
        createdAt: Date = .now,
        dueDate: Date? = nil,
        reminderDate: Date? = nil,
        isStarred: Bool = false,
        priority: Priority = .none,
        focusSeconds: Int = 0,
        remoteID: Int? = nil
    ) {
        self.id = id
        self.title = title
        self.notes = notes
        self.isCompleted = isCompleted
        self.completedAt = completedAt
        self.createdAt = createdAt
        self.dueDate = dueDate
        self.reminderDate = reminderDate
        self.isStarred = isStarred
        self.priorityRaw = priority.rawValue
        self.focusSeconds = focusSeconds
        self.remoteID = remoteID
    }
}

extension TodoItem {
    /// Whether an open task's due day has already passed.
    public func isOverdue(now: Date = .now, calendar: Calendar = .current) -> Bool {
        guard !isCompleted, let dueDate else { return false }
        return dueDate < calendar.startOfDay(for: now)
    }
}
