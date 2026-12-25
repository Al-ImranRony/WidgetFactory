import SwiftUI
import WidgetFactoryCore
import WidgetKit

struct ProgressWidgetView: View {
    @Environment(\.widgetFamily) private var family
    let entry: ProgressEntry

    private var progress: DayProgress { entry.progress }
    private let tint = Color(hex: SmartList.today.colorHex)

    var body: some View {
        Group {
            switch family {
            case .accessoryCircular: circular
            case .accessoryRectangular: rectangular
            case .accessoryInline: inline
            default: ring
            }
        }
        .widgetURL(DeepLink.list(.smart(.today)).url)
    }

    /// A short sentence describing the day, used where there is no room for numbers and a title.
    private var summary: String {
        if progress.total == 0 { return "Nothing planned" }
        if progress.isAllDone { return "All done today" }
        return progress.remaining == 1 ? "1 task left" : "\(progress.remaining) tasks left"
    }

    private var circular: some View {
        Gauge(value: progress.fraction) {
            Image(systemName: "checkmark")
        } currentValueLabel: {
            Text(progress.remaining, format: .number)
        }
        .gaugeStyle(.accessoryCircularCapacity)
        .accessibilityLabel("Do Today")
        .accessibilityValue(summary)
    }

    private var rectangular: some View {
        VStack(alignment: .leading, spacing: 2) {
            Label(SmartList.today.title, systemImage: "checklist")
                .font(.headline)
                .widgetAccentable()
            Text(entry.nextTitle ?? summary)
                .lineLimit(1)
            Gauge(value: progress.fraction) {
                EmptyView()
            } currentValueLabel: {
                Text("\(progress.completed)/\(progress.total)")
            }
            .gaugeStyle(.accessoryLinearCapacity)
        }
        .accessibilityElement(children: .combine)
    }

    private var inline: some View {
        Label(summary, systemImage: "checklist")
    }

    private var ring: some View {
        VStack(spacing: 8) {
            ProgressRing(fraction: progress.fraction, lineWidth: 9, tint: tint) {
                Text(progress.fraction, format: .percent.precision(.fractionLength(0)))
                    .font(.system(.title3, design: .rounded).bold().monospacedDigit())
            }
            .widgetAccentable()
            Text(summary)
                .font(.caption.weight(.semibold))
                .foregroundStyle(.secondary)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
    }
}
