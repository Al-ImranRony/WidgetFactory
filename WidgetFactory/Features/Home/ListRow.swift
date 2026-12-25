import SwiftUI
import WidgetFactoryCore

/// One of the user's lists on the home screen.
struct ListRow: View {
    let list: TodoList

    private var openCount: Int {
        list.items.count { !$0.isCompleted }
    }

    var body: some View {
        HStack(spacing: 12) {
            IconBadge(symbol: list.symbol, color: Color(hex: list.colorHex))
            Text(list.name)
                .font(.body.weight(.medium))
                .lineLimit(1)
            Spacer()
            Text(openCount, format: .number)
                .foregroundStyle(.secondary)
                .monospacedDigit()
            Image(systemName: "chevron.right")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(.tertiary)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .contentShape(Rectangle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(list.name), \(openCount) open")
        .accessibilityAddTraits(.isButton)
    }
}
