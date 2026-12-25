import SwiftUI
import WidgetFactoryCore

/// A task in a list: check box, title, a line of details and a star.
struct TodoRow: View {
    let item: TodoItem
    /// Whether to show which list the task is in. Off inside that list's own screen.
    var showsListName = true
    var tint: Color = .accentColor
    let onToggle: () -> Void
    let onStar: () -> Void

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            CheckButton(isOn: item.isCompleted, title: item.title, tint: tint, action: onToggle)

            VStack(alignment: .leading, spacing: 4) {
                HStack(alignment: .firstTextBaseline, spacing: 5) {
                    if item.priority != .none, !item.isCompleted {
                        Text(item.priority.marker)
                            .fontWeight(.heavy)
                            .foregroundStyle(priorityColor)
                            .accessibilityLabel("\(item.priority.title) priority")
                    }
                    Text(item.title)
                        .strikethrough(item.isCompleted)
                        .foregroundStyle(item.isCompleted ? .secondary : .primary)
                }
                if hasDetails {
                    details
                }
            }
            .padding(.top, 5)

            Spacer(minLength: 8)

            Button(action: onStar) {
                Image(systemName: item.isStarred ? "star.fill" : "star")
                    .foregroundStyle(item.isStarred ? Color.yellow : Color.secondary.opacity(0.5))
                    .frame(width: 32, height: 32)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(item.isStarred ? "Remove star" : "Add star")
        }
        .padding(.vertical, 2)
    }

    private var hasDetails: Bool {
        item.dueDate != nil || item.reminderDate != nil || !item.notes.isEmpty
            || (showsListName && item.list != nil)
    }

    private var details: some View {
        HStack(spacing: 10) {
            if let dueDate = item.dueDate {
                Label(DueLabel.text(for: dueDate), systemImage: "calendar")
                    .foregroundStyle(item.isOverdue() ? Color.red : Color.secondary)
            }
            if let reminderDate = item.reminderDate {
                Label {
                    Text(reminderDate, format: .dateTime.hour().minute())
                } icon: {
                    Image(systemName: "bell")
                }
            }
            if showsListName, let list = item.list {
                Label {
                    Text(list.name)
                } icon: {
                    Image(systemName: "circle.fill")
                        .foregroundStyle(Color(hex: list.colorHex))
                        .imageScale(.small)
                }
            }
            if !item.notes.isEmpty {
                Image(systemName: "text.alignleft")
                    .accessibilityLabel("Has notes")
            }
        }
        .labelStyle(.compact)
        .font(.caption)
        .foregroundStyle(.secondary)
        .lineLimit(1)
    }

    private var priorityColor: Color {
        switch item.priority {
        case .high: .red
        case .medium: .orange
        case .low: .blue
        case .none: .secondary
        }
    }
}

/// A label with its icon and title set tightly together, for a row's detail line.
private struct CompactLabelStyle: LabelStyle {
    func makeBody(configuration: Configuration) -> some View {
        HStack(spacing: 3) {
            configuration.icon
            configuration.title
        }
    }
}

extension LabelStyle where Self == CompactLabelStyle {
    fileprivate static var compact: CompactLabelStyle { CompactLabelStyle() }
}
