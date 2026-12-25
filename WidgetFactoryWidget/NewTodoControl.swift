import AppIntents
import SwiftUI
import WidgetKit

/// A Control Center and Lock Screen button that opens the app on the new-task sheet.
struct NewTodoControl: ControlWidget {
    static let kind = "NewTodoControl"

    var body: some ControlWidgetConfiguration {
        StaticControlConfiguration(kind: Self.kind) {
            ControlWidgetButton(action: OpenNewTodoIntent()) {
                Label("New Task", systemImage: "plus.circle.fill")
            }
        }
        .displayName("New Task")
        .description("Open WidgetFactory ready to add a task.")
    }
}
