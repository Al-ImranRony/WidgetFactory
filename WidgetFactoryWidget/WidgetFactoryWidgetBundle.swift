import SwiftUI
import WidgetKit

@main
struct WidgetFactoryWidgetBundle: WidgetBundle {
    var body: some Widget {
        TasksWidget()
        ProgressWidget()
        FocusLiveActivity()
        NewTodoControl()
    }
}
