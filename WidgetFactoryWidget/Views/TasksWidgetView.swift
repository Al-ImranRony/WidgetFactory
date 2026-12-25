import SwiftUI
import WidgetFactoryCore
import WidgetKit

struct TasksWidgetView: View {
    @Environment(\.widgetFamily) private var family
    let entry: TasksEntry

    private var tint: Color { Color(hex: entry.list.colorHex) }

    var body: some View {
        Group {
            switch family {
            case .systemSmall: small
            case .systemMedium: medium
            default: large
            }
        }
        // Tapping anywhere that is not a check box or a title opens the list.
        .widgetURL(DeepLink.list(entry.list.source).url)
    }

    // MARK: - Families

    private var small: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 6) {
                IconBadge(symbol: entry.list.symbol, color: tint, size: 24)
                Text(entry.list.title)
                    .font(.footnote.weight(.semibold))
                    .lineLimit(1)
                Spacer(minLength: 0)
                Text(entry.openCount, format: .number)
                    .font(.headline.monospacedDigit())
                    .foregroundStyle(tint)
                    .widgetAccentable()
            }
            content(rows: 3, font: .footnote)
        }
    }

    private var medium: some View {
        HStack(alignment: .top, spacing: 10) {
            VStack(alignment: .leading, spacing: 4) {
                IconBadge(symbol: entry.list.symbol, color: tint, size: 30)
                Spacer(minLength: 0)
                Text(entry.openCount, format: .number)
                    .font(.system(size: 34, weight: .bold, design: .rounded).monospacedDigit())
                    .foregroundStyle(tint)
                    .widgetAccentable()
                Text(entry.list.title)
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            .frame(width: 80, alignment: .leading)

            VStack(alignment: .leading, spacing: 6) {
                content(rows: 4, font: .subheadline)
            }
        }
    }

    private var large: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 10) {
                IconBadge(symbol: entry.list.symbol, color: tint, size: 34)
                VStack(alignment: .leading, spacing: 0) {
                    Text(entry.list.title)
                        .font(.headline)
                    Text(entry.openCount == 1 ? "1 task open" : "\(entry.openCount) tasks open")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer(minLength: 0)
                Link(destination: DeepLink.newItem.url) {
                    Image(systemName: "plus.circle.fill")
                        .font(.title)
                        .foregroundStyle(tint)
                        .widgetAccentable()
                }
                .accessibilityLabel("New task")
            }
            Divider()
            VStack(alignment: .leading, spacing: 9) {
                content(rows: TasksEntry.maximumRows, font: .subheadline)
            }
        }
    }

    // MARK: - Pieces

    /// The task rows, or a message when there is nothing to show, followed by a spacer that pins
    /// everything to the top.
    @ViewBuilder
    private func content(rows: Int, font: Font) -> some View {
        if entry.items.isEmpty {
            Spacer(minLength: 0)
            Label("All clear", systemImage: "checkmark.seal.fill")
                .font(font.weight(.medium))
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity, alignment: .center)
            Spacer(minLength: 0)
        } else {
            let visible = entry.items.prefix(rows)
            ForEach(visible) { item in
                TaskRowView(item: item, tint: tint, font: font)
            }
            Spacer(minLength: 0)
            let hidden = entry.openCount - visible.count { !$0.isCompleted }
            if hidden > 0, family != .systemSmall {
                Text("+\(hidden) more")
                    .font(.caption2.weight(.medium))
                    .foregroundStyle(.secondary)
            }
        }
    }
}
