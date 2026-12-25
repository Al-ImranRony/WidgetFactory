import Foundation

/// How a list of tasks is ordered.
///
/// Every order keeps open tasks above completed ones, and completed ones newest-first; the cases
/// differ only in how open tasks are arranged.
public enum TodoSort: String, CaseIterable, Identifiable, Sendable {
    /// Earliest due first, then highest priority, then oldest.
    case smart
    case dueDate
    case priority
    case title
    case newest

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .smart: "Smart"
        case .dueDate: "Due Date"
        case .priority: "Priority"
        case .title: "Title"
        case .newest: "Newest First"
        }
    }

    public func sorted(_ items: [TodoItem]) -> [TodoItem] {
        items.sorted(by: areInIncreasingOrder)
    }

    func areInIncreasingOrder(_ lhs: TodoItem, _ rhs: TodoItem) -> Bool {
        if lhs.isCompleted != rhs.isCompleted {
            return !lhs.isCompleted
        }
        if lhs.isCompleted {
            let left = lhs.completedAt ?? .distantPast
            let right = rhs.completedAt ?? .distantPast
            return left != right ? left > right : tieBreak(lhs, rhs)
        }

        let comparisons: [ComparisonResult] =
            switch self {
            case .smart:
                [compareDue(lhs, rhs), comparePriority(lhs, rhs), compareCreated(lhs, rhs)]
            case .dueDate:
                [compareDue(lhs, rhs), compareCreated(lhs, rhs)]
            case .priority:
                [comparePriority(lhs, rhs), compareDue(lhs, rhs), compareCreated(lhs, rhs)]
            case .title:
                [lhs.title.localizedStandardCompare(rhs.title), compareCreated(lhs, rhs)]
            case .newest:
                [compareCreated(rhs, lhs)]
            }

        for comparison in comparisons where comparison != .orderedSame {
            return comparison == .orderedAscending
        }
        return tieBreak(lhs, rhs)
    }

    /// Earlier due dates first; tasks without one go last.
    private func compareDue(_ lhs: TodoItem, _ rhs: TodoItem) -> ComparisonResult {
        switch (lhs.dueDate, rhs.dueDate) {
        case (nil, nil): .orderedSame
        case (nil, _): .orderedDescending
        case (_, nil): .orderedAscending
        case let (left?, right?): left.compare(right)
        }
    }

    /// Higher priority first.
    private func comparePriority(_ lhs: TodoItem, _ rhs: TodoItem) -> ComparisonResult {
        if lhs.priority == rhs.priority { return .orderedSame }
        return lhs.priority > rhs.priority ? .orderedAscending : .orderedDescending
    }

    private func compareCreated(_ lhs: TodoItem, _ rhs: TodoItem) -> ComparisonResult {
        lhs.createdAt.compare(rhs.createdAt)
    }

    /// Gives two otherwise-equal tasks a fixed order so lists do not reshuffle between renders.
    private func tieBreak(_ lhs: TodoItem, _ rhs: TodoItem) -> Bool {
        lhs.id.uuidString < rhs.id.uuidString
    }
}
