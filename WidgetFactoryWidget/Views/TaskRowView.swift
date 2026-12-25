import AppIntents
import SwiftUI
import WidgetFactoryCore
import WidgetKit

/// One task in a widget. The circle is a button that runs `SetTodoCompletedIntent` without
/// opening the app; the title opens the task.
struct TaskRowView: View {
    let item: TodoSnapshot
    let tint: Color
    var font: Font = .subheadline

    var body: some View {
        HStack(spacing: 7) {
            Button(intent: SetTodoCompletedIntent(itemID: item.id, isCompleted: !item.isCompleted)) {
                Image(systemName: item.isCompleted ? "checkmark.circle.fill" : "circle")
                    .font(font.weight(.medium))
                    .imageScale(.large)
                    .foregroundStyle(item.isCompleted ? tint : Color.secondary)
                    .widgetAccentable()
            }
            .buttonStyle(.plain)
            .accessibilityLabel(item.isCompleted ? "Mark “\(item.title)” as not done" : "Mark “\(item.title)” as done")

            Link(destination: DeepLink.item(item.id).url) {
                HStack(spacing: 4) {
                    if item.priority != .none, !item.isCompleted {
                        Text(item.priority.marker)
                            .fontWeight(.heavy)
                            .foregroundStyle(.red)
                    }
                    Text(item.title)
                        .strikethrough(item.isCompleted)
                        .foregroundStyle(item.isCompleted ? .secondary : .primary)
                    Spacer(minLength: 0)
                }
                .font(font)
                .lineLimit(1)
            }
            // Dims the row while the toggle is on its way to the store.
            .invalidatableContent()
        }
    }
}
