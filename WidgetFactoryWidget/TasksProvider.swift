import SwiftData
import WidgetFactoryCore
import WidgetKit

/// Builds the Tasks widget's timeline from the store it shares with the app.
struct TasksProvider: AppIntentTimelineProvider {
    func placeholder(in context: Context) -> TasksEntry {
        .placeholder
    }

    func snapshot(for configuration: SelectListIntent, in context: Context) async -> TasksEntry {
        let entry = await Self.entry(for: configuration, at: .now)
        // In the widget gallery an empty widget says nothing about what it does.
        return context.isPreview && entry.items.isEmpty ? .placeholder : entry
    }

    func timeline(for configuration: SelectListIntent, in context: Context) async -> Timeline<TasksEntry> {
        var entries: [TasksEntry] = []
        for date in TimelinePlanner.entryDates() {
            entries.append(await Self.entry(for: configuration, at: date))
        }
        return Timeline(entries: entries, policy: .atEnd)
    }

    /// The widget's content as it should look at `date`.
    @MainActor
    private static func entry(for configuration: SelectListIntent, at date: Date) -> TasksEntry {
        let repository = TodoRepository(context: TodoStore.operationContext())

        // A widget configured for a list that has since been deleted falls back to Do Today.
        var source = configuration.list?.source ?? .smart(.today)
        var descriptor = try? repository.descriptor(for: source)
        if descriptor == nil {
            source = .smart(.today)
            descriptor = ListDescriptor(.today)
        }

        let open = (try? repository.items(in: source, now: date)) ?? []
        let finishedToday = ((try? repository.items(in: source, includeCompleted: true, now: date)) ?? [])
            .filter { item in
                guard item.isCompleted, let completedAt = item.completedAt else { return false }
                return Calendar.current.isDate(completedAt, inSameDayAs: date)
            }

        return TasksEntry(
            date: date,
            list: descriptor ?? ListDescriptor(.today),
            items: Array((open + finishedToday).prefix(TasksEntry.maximumRows)).map(TodoSnapshot.init),
            openCount: open.count
        )
    }
}
