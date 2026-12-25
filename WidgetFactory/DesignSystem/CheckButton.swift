import SwiftUI

/// The round check box at the start of a task row.
struct CheckButton: View {
    let isOn: Bool
    /// The task's title, for the accessibility label.
    let title: String
    var tint: Color = .accentColor
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: isOn ? "checkmark.circle.fill" : "circle")
                .font(.title2)
                .foregroundStyle(isOn ? tint : Color.secondary)
                .contentTransition(.symbolEffect(.replace))
                .frame(width: 32, height: 32)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .sensoryFeedback(.success, trigger: isOn) { _, isNowOn in isNowOn }
        .accessibilityLabel(isOn ? "Mark “\(title)” as not done" : "Mark “\(title)” as done")
        .accessibilityIdentifier("check-\(title)")
    }
}
