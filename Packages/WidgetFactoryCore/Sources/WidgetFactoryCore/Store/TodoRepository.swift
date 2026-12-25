import Foundation
import SwiftData

public enum TodoError: Error, Equatable, LocalizedError {
    case emptyTitle

    public var errorDescription: String? {
        switch self {
        case .emptyTitle: "A task needs a title."
        }
    }
}

/// Every read and write of tasks and lists goes through here, so the app, the widgets and the
/// App Intents cannot disagree about what an operation means.
///
/// A repository wraps one `ModelContext` and, like the context, must stay on the actor that
/// created it.
public final class TodoRepository {
    public let context: ModelContext

    public init(context: ModelContext) {
        self.context = context
    }

    // MARK: - Tasks

    @discardableResult
    public func addItem(
        title: String,
        notes: String = "",
        dueDate: Date? = nil,
        reminderDate: Date? = nil,
        priority: Priority = .none,
        isStarred: Bool = false,
        list: TodoList? = nil,
        now: Date = .now
    ) throws -> TodoItem {
        let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { throw TodoError.emptyTitle }

        let item = TodoItem(
            title: trimmed,
            notes: notes,
            createdAt: now,
            dueDate: dueDate,
            reminderDate: reminderDate,
            isStarred: isStarred,
            priority: priority
        )
        context.insert(item)
        item.list = list
        try context.save()
        return item
    }

    @discardableResult
    public func addItem(from draft: TodoDraft, now: Date = .now, calendar: Calendar = .current) throws -> TodoItem {
        try addItem(
            title: draft.title,
            notes: draft.notes,
            dueDate: draft.resolvedDueDate(calendar: calendar),
            reminderDate: draft.resolvedReminderDate,
            priority: draft.priority,
            isStarred: draft.isStarred,
            list: try draft.listID.flatMap(list(id:)),
            now: now
        )
    }

    /// Writes a draft's values onto an existing task.
    public func apply(_ draft: TodoDraft, to item: TodoItem, calendar: Calendar = .current) throws {
        guard draft.isValid else { throw TodoError.emptyTitle }
        item.title = draft.trimmedTitle
        item.notes = draft.notes
        item.dueDate = draft.resolvedDueDate(calendar: calendar)
        item.reminderDate = draft.resolvedReminderDate
        item.priority = draft.priority
        item.isStarred = draft.isStarred
        item.list = try draft.listID.flatMap(list(id:))
        try context.save()
    }

    public func item(id: UUID) throws -> TodoItem? {
        var descriptor = FetchDescriptor<TodoItem>(predicate: #Predicate { $0.id == id })
        descriptor.fetchLimit = 1
        return try context.fetch(descriptor).first
    }

    public func allItems() throws -> [TodoItem] {
        try context.fetch(FetchDescriptor<TodoItem>())
    }

    /// The open tasks in a list, sorted. With `includeCompleted`, the list's completed tasks
    /// follow the open ones.
    ///
    /// Membership is decided in memory by `ListSource`, not by a store predicate. A personal task
    /// list is small, and this keeps a single definition of each list that the app, the widgets
    /// and the tests all share.
    public func items(
        in source: ListSource,
        includeCompleted: Bool = false,
        now: Date = .now,
        calendar: Calendar = .current,
        sort: TodoSort = .smart
    ) throws -> [TodoItem] {
        let matching = try allItems().filter { item in
            source.contains(item, now: now, calendar: calendar)
                || (includeCompleted && source.containsCompleted(item, now: now, calendar: calendar))
        }
        return sort.sorted(matching)
    }

    /// Completes or re-opens a task. Asking for the state a task is already in changes nothing,
    /// so a second tap on a widget's check box cannot move the time the task was completed.
    public func setCompleted(_ item: TodoItem, _ completed: Bool, now: Date = .now) throws {
        guard item.isCompleted != completed else { return }
        item.isCompleted = completed
        item.completedAt = completed ? now : nil
        try context.save()
    }

    public func setStarred(_ item: TodoItem, _ starred: Bool) throws {
        item.isStarred = starred
        try context.save()
    }

    public func setReminder(_ item: TodoItem, _ date: Date?) throws {
        item.reminderDate = date
        try context.save()
    }

    public func addFocus(seconds: Int, to item: TodoItem) throws {
        guard seconds > 0 else { return }
        item.focusSeconds += seconds
        try context.save()
    }

    public func delete(_ item: TodoItem) throws {
        context.delete(item)
        try context.save()
    }

    /// Deletes every completed task and returns the identifiers of the tasks it removed.
    @discardableResult
    public func deleteCompleted() throws -> [UUID] {
        let completed = try context.fetch(FetchDescriptor<TodoItem>(predicate: #Predicate { $0.isCompleted }))
        let ids = completed.map(\.id)
        completed.forEach(context.delete)
        try context.save()
        return ids
    }

    // MARK: - Lists

    @discardableResult
    public func addList(
        name: String,
        symbol: String = ListPalette.defaultSymbol,
        colorHex: String = ListPalette.defaultColorHex,
        now: Date = .now
    ) throws -> TodoList {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { throw TodoError.emptyTitle }
        let list = TodoList(name: trimmed, symbol: symbol, colorHex: colorHex, createdAt: now)
        context.insert(list)
        try context.save()
        return list
    }

    public func list(id: UUID) throws -> TodoList? {
        var descriptor = FetchDescriptor<TodoList>(predicate: #Predicate { $0.id == id })
        descriptor.fetchLimit = 1
        return try context.fetch(descriptor).first
    }

    public func lists() throws -> [TodoList] {
        try context.fetch(FetchDescriptor<TodoList>(sortBy: [SortDescriptor(\.createdAt)]))
    }

    public func updateList(_ list: TodoList, name: String, symbol: String, colorHex: String) throws {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { throw TodoError.emptyTitle }
        list.name = trimmed
        list.symbol = symbol
        list.colorHex = colorHex
        try context.save()
    }

    /// Deletes a list and, through the cascade rule, every task in it.
    public func deleteList(_ list: TodoList) throws {
        context.delete(list)
        try context.save()
    }

    /// The name, symbol and colour of a list, or `nil` for a custom list that no longer exists.
    public func descriptor(for source: ListSource) throws -> ListDescriptor? {
        switch source {
        case .smart(let list):
            ListDescriptor(list)
        case .custom(let id):
            try list(id: id).map(ListDescriptor.init)
        }
    }

    /// Whether a deep link still points at something. A link to a task or a list that has since
    /// been deleted, for example from an old notification, should be ignored.
    public func canOpen(_ link: DeepLink) throws -> Bool {
        switch link {
        case .item(let id), .focus(let id):
            try item(id: id) != nil
        case .list(.custom(let id)):
            try list(id: id) != nil
        case .list(.smart), .newItem:
            true
        }
    }

    /// How many open tasks each smart list holds.
    public func smartListCounts(now: Date = .now, calendar: Calendar = .current) throws -> [SmartList: Int] {
        let items = try allItems()
        var counts: [SmartList: Int] = [:]
        for list in SmartList.allCases {
            counts[list] = items.count { list.contains($0, now: now, calendar: calendar) }
        }
        return counts
    }

    // MARK: - Import

    /// Adds sample tasks fetched from the network, skipping any that were imported before.
    /// Returns how many were added.
    ///
    /// A sample task that arrives already completed is stored without a completion time: it was
    /// not finished today, and giving it one would inflate today's progress and the streak.
    @discardableResult
    public func importRemote(_ remote: [RemoteTodo], into list: TodoList? = nil, now: Date = .now) throws -> Int {
        let known = Set(try allItems().compactMap(\.remoteID))
        var seen = known
        var added = 0
        for todo in remote where !seen.contains(todo.id) {
            let title = todo.todo.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !title.isEmpty else { continue }
            seen.insert(todo.id)
            let item = TodoItem(
                title: title,
                isCompleted: todo.completed,
                completedAt: nil,
                createdAt: now,
                remoteID: todo.id
            )
            context.insert(item)
            item.list = list
            added += 1
        }
        try context.save()
        return added
    }
}
