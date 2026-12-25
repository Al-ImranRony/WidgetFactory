import SwiftUI
import WidgetFactoryCore
import WidgetKit

/// The home-screen widget: a list of the user's choice, with check boxes that work in place.
struct TasksWidget: Widget {
    static let kind = "TasksWidget"

    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: Self.kind, intent: SelectListIntent.self, provider: TasksProvider()) { entry in
            TasksWidgetView(entry: entry)
                .containerBackground(.background, for: .widget)
        }
        .configurationDisplayName("Tasks")
        .description("See a list and tick tasks off without opening the app.")
        .supportedFamilies([.systemSmall, .systemMedium, .systemLarge])
    }
}

#Preview("Small", as: .systemSmall) {
    TasksWidget()
} timeline: {
    TasksEntry.placeholder
}

#Preview("Medium", as: .systemMedium) {
    TasksWidget()
} timeline: {
    TasksEntry.placeholder
}

#Preview("Large", as: .systemLarge) {
    TasksWidget()
} timeline: {
    TasksEntry.placeholder
    TasksEntry(date: .now, list: ListDescriptor(.today), items: [], openCount: 0)
}
