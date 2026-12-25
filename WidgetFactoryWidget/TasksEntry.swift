import WidgetFactoryCore
import WidgetKit

/// What the Tasks widget shows at one moment.
struct TasksEntry: TimelineEntry {
    /// The most rows any family of the widget draws.
    static let maximumRows = 8

    let date: Date
    let list: ListDescriptor
    /// Open tasks in smart order, followed by tasks finished today so a tick can be undone.
    let items: [TodoSnapshot]
    /// How many tasks in the list are still open, which can be more than `items` holds.
    let openCount: Int

    var hiddenCount: Int {
        max(0, openCount - items.count { !$0.isCompleted })
    }

    /// Shown in the widget gallery and while real data loads.
    static let placeholder = TasksEntry(
        date: .now,
        list: ListDescriptor(.today),
        items: [
            TodoSnapshot(title: "Ship the widget release", priority: .high),
            TodoSnapshot(title: "Review pull requests"),
            TodoSnapshot(title: "Evening run, 5 km"),
            TodoSnapshot(title: "Water the plants", isCompleted: true),
        ],
        openCount: 3
    )
}
