import SwiftUI
import WidgetFactoryCore
import WidgetKit

struct ProgressEntry: TimelineEntry {
    let date: Date
    let progress: DayProgress
    /// The first open task due today, if there is one.
    let nextTitle: String?

    static let placeholder = ProgressEntry(
        date: .now, progress: DayProgress(completed: 2, total: 5), nextTitle: "Ship the widget release")
}

struct ProgressProvider: TimelineProvider {
    func placeholder(in context: Context) -> ProgressEntry {
        .placeholder
    }

    func getSnapshot(in context: Context, completion: @escaping @Sendable (ProgressEntry) -> Void) {
        let isPreview = context.isPreview
        Task { @MainActor in
            let entry = Self.entry(at: .now)
            // In the widget gallery an empty ring says nothing about what the widget does.
            completion(isPreview && entry.progress.total == 0 ? .placeholder : entry)
        }
    }

    func getTimeline(in context: Context, completion: @escaping @Sendable (Timeline<ProgressEntry>) -> Void) {
        Task { @MainActor in
            let entries = TimelinePlanner.entryDates().map(Self.entry(at:))
            completion(Timeline(entries: entries, policy: .atEnd))
        }
    }

    @MainActor
    private static func entry(at date: Date) -> ProgressEntry {
        let repository = TodoRepository(context: TodoStore.operationContext())
        let items = (try? repository.allItems()) ?? []
        let next = TodoSort.smart.sorted(items.filter { SmartList.today.contains($0, now: date) }).first
        return ProgressEntry(
            date: date,
            progress: TodoStats.progress(for: items, now: date),
            nextTitle: next?.title
        )
    }
}

/// Today's progress, for the Lock Screen and as a small home-screen ring.
struct ProgressWidget: Widget {
    static let kind = "ProgressWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: Self.kind, provider: ProgressProvider()) { entry in
            ProgressWidgetView(entry: entry)
                .containerBackground(.background, for: .widget)
        }
        .configurationDisplayName("Today's Progress")
        .description("How much of today's work is done.")
        .supportedFamilies([.systemSmall, .accessoryCircular, .accessoryRectangular, .accessoryInline])
    }
}

#Preview("Ring", as: .systemSmall) {
    ProgressWidget()
} timeline: {
    ProgressEntry.placeholder
}

#Preview("Lock Screen", as: .accessoryRectangular) {
    ProgressWidget()
} timeline: {
    ProgressEntry.placeholder
    ProgressEntry(date: .now, progress: DayProgress(completed: 5, total: 5), nextTitle: nil)
}
