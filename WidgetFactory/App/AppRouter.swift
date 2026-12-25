import SwiftUI
import WidgetFactoryCore

/// Where the user is: the navigation stack and the sheet on top of it.
///
/// Destinations are identifiers, never model objects, so navigation state stays valid when the
/// model context is replaced.
@MainActor
@Observable
final class AppRouter {
    enum Sheet: Identifiable, Hashable {
        case newItem(ListSource?)
        case editItem(UUID)
        case newList
        case editList(UUID)
        case focus(UUID)
        case insights
        case settings

        var id: String {
            switch self {
            case .newItem(let source): "newItem-\(source?.rawID ?? "none")"
            case .editItem(let id): "editItem-\(id)"
            case .newList: "newList"
            case .editList(let id): "editList-\(id)"
            case .focus(let id): "focus-\(id)"
            case .insights: "insights"
            case .settings: "settings"
            }
        }
    }

    var path: [ListSource] = []
    var sheet: Sheet?

    /// Goes to a deep link's destination. The caller has already checked that it exists.
    func open(_ link: DeepLink) {
        switch link {
        case .item(let id):
            sheet = .editItem(id)
        case .focus(let id):
            sheet = .focus(id)
        case .list(let source):
            sheet = nil
            path = [source]
        case .newItem:
            // A new task started while looking at a list goes into that list.
            sheet = .newItem(path.last)
        }
    }
}
