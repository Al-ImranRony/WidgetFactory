import Foundation

/// Identifies any list a screen or a widget can show: a built-in smart list or one the user made.
public enum ListSource: Hashable, Codable, Sendable {
    case smart(SmartList)
    case custom(UUID)

    /// A stable string form, used for widget configuration and App Intent entities:
    /// `smart:today` or `list:<uuid>`.
    public var rawID: String {
        switch self {
        case .smart(let list): "smart:\(list.rawValue)"
        case .custom(let id): "list:\(id.uuidString)"
        }
    }

    public init?(rawID: String) {
        let parts = rawID.split(separator: ":", maxSplits: 1, omittingEmptySubsequences: false)
        guard parts.count == 2 else { return nil }
        switch parts[0] {
        case "smart":
            guard let list = SmartList(rawValue: String(parts[1])) else { return nil }
            self = .smart(list)
        case "list":
            guard let id = UUID(uuidString: String(parts[1])) else { return nil }
            self = .custom(id)
        default:
            return nil
        }
    }

    /// Whether an open task belongs in this list.
    public func contains(_ item: TodoItem, now: Date = .now, calendar: Calendar = .current) -> Bool {
        switch self {
        case .smart(let list):
            list.contains(item, now: now, calendar: calendar)
        case .custom(let id):
            !item.isCompleted && item.list?.id == id
        }
    }

    /// Whether a completed task should be listed under this list's "Completed" section.
    public func containsCompleted(_ item: TodoItem, now: Date = .now, calendar: Calendar = .current) -> Bool {
        switch self {
        case .smart(let list):
            list.containsCompleted(item, now: now, calendar: calendar)
        case .custom(let id):
            item.isCompleted && item.list?.id == id
        }
    }
}

/// What is needed to draw a list's header or row: its name, symbol and colour.
public struct ListDescriptor: Hashable, Sendable {
    public let source: ListSource
    public let title: String
    public let symbol: String
    public let colorHex: String

    public init(source: ListSource, title: String, symbol: String, colorHex: String) {
        self.source = source
        self.title = title
        self.symbol = symbol
        self.colorHex = colorHex
    }

    public init(_ list: SmartList) {
        self.init(source: .smart(list), title: list.title, symbol: list.symbol, colorHex: list.colorHex)
    }

    public init(_ list: TodoList) {
        self.init(source: .custom(list.id), title: list.name, symbol: list.symbol, colorHex: list.colorHex)
    }
}
