import Foundation

/// Every place a URL can take the user inside the app. Widgets, notifications and App Intents
/// build these; the app parses them. Nothing else constructs `widgetfactory://` URLs by hand.
///
/// ```
/// widgetfactory://item/<uuid>          open a task
/// widgetfactory://focus/<uuid>         open a task's focus session
/// widgetfactory://list/smart/<name>    open a smart list
/// widgetfactory://list/custom/<uuid>   open one of the user's lists
/// widgetfactory://new                  start a new task
/// ```
public enum DeepLink: Equatable, Sendable {
    case item(UUID)
    case focus(UUID)
    case list(ListSource)
    case newItem

    public static let scheme = "widgetfactory"

    /// Returns `nil` for anything that is not a well-formed link in the current format, including
    /// version 1's `widgetfactory://todo/<number>`, so stale widgets and notifications are ignored
    /// rather than misrouted.
    public init?(url: URL) {
        guard url.scheme?.lowercased() == Self.scheme, let host = url.host() else { return nil }
        let path = url.pathComponents.filter { $0 != "/" }

        switch (host, path.count) {
        case ("new", 0):
            self = .newItem
        case ("item", 1):
            guard let id = UUID(uuidString: path[0]) else { return nil }
            self = .item(id)
        case ("focus", 1):
            guard let id = UUID(uuidString: path[0]) else { return nil }
            self = .focus(id)
        case ("list", 2) where path[0] == "smart":
            guard let list = SmartList(rawValue: path[1]) else { return nil }
            self = .list(.smart(list))
        case ("list", 2) where path[0] == "custom":
            guard let id = UUID(uuidString: path[1]) else { return nil }
            self = .list(.custom(id))
        default:
            return nil
        }
    }

    public var url: URL {
        let string =
            switch self {
            case .item(let id): "\(Self.scheme)://item/\(id.uuidString)"
            case .focus(let id): "\(Self.scheme)://focus/\(id.uuidString)"
            case .list(.smart(let list)): "\(Self.scheme)://list/smart/\(list.rawValue)"
            case .list(.custom(let id)): "\(Self.scheme)://list/custom/\(id.uuidString)"
            case .newItem: "\(Self.scheme)://new"
            }
        // Every component above is an identifier made of URL-safe characters.
        return URL(string: string)!
    }
}
