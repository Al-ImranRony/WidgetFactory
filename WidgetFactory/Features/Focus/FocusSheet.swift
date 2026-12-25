import SwiftUI
import WidgetFactoryCore

/// A focus timer for one task. While it runs, the same countdown is shown as a Live Activity.
struct FocusSheet: View {
    let item: TodoItem

    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @AppStorage(FocusLength.storageKey) private var minutes = FocusLength.defaultMinutes

    /// The running session, if it belongs to this task.
    private var session: FocusSessionController.Session? {
        guard let session = model.focus.session, session.itemID == item.id else { return nil }
        return session
    }

    private var tint: Color {
        Color(hex: item.list?.colorHex ?? SmartList.today.colorHex)
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 32) {
                VStack(spacing: 6) {
                    Text(session == nil ? "Ready to focus on" : "Focusing on")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                    Text(item.title)
                        .font(.title2.bold())
                        .multilineTextAlignment(.center)
                }

                if let session {
                    TimelineView(.periodic(from: .now, by: 1)) { timeline in
                        running(session, at: timeline.date)
                    }
                } else {
                    setup
                }
            }
            .padding(24)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .navigationTitle("Focus")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close") { dismiss() }
                }
            }
        }
    }

    private var setup: some View {
        VStack(spacing: 32) {
            ProgressRing(fraction: 0, lineWidth: 16, tint: tint) {
                VStack(spacing: 0) {
                    Text(minutes, format: .number)
                        .font(.system(size: 64, weight: .bold, design: .rounded))
                    Text("minutes")
                        .foregroundStyle(.secondary)
                }
            }
            .frame(width: 240, height: 240)

            Picker("Session Length", selection: $minutes) {
                ForEach(FocusLength.options, id: \.self) { option in
                    Text("\(option) min").tag(option)
                }
            }
            .pickerStyle(.segmented)

            VStack(spacing: 10) {
                Button {
                    model.startFocus(on: item, minutes: minutes)
                } label: {
                    Label("Start Focus", systemImage: "play.fill")
                        .font(.headline)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 6)
                }
                .buttonStyle(.borderedProminent)
                .buttonBorderShape(.capsule)
                .controlSize(.large)
                .tint(tint)
                .accessibilityIdentifier("startFocusButton")

                if model.focus.session != nil {
                    Text("Starting here ends the session that is already running.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                }
            }
        }
    }

    private func running(_ session: FocusSessionController.Session, at date: Date) -> some View {
        VStack(spacing: 32) {
            ProgressRing(fraction: session.progress(at: date), lineWidth: 16, tint: tint) {
                VStack(spacing: 2) {
                    Text(Duration.seconds(session.remaining(at: date)), format: .time(pattern: .minuteSecond))
                        .font(.system(size: 56, weight: .bold, design: .rounded).monospacedDigit())
                        .contentTransition(.numericText(countsDown: true))
                    Text(session.isOver(at: date) ? "Time's up" : "remaining")
                        .foregroundStyle(.secondary)
                }
            }
            .frame(width: 240, height: 240)
            .accessibilityLabel("Time remaining")

            VStack(spacing: 10) {
                Button {
                    model.endFocus(markDone: true)
                    dismiss()
                } label: {
                    Label("Finish and Mark Done", systemImage: "checkmark")
                        .font(.headline)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 6)
                }
                .buttonStyle(.borderedProminent)
                .buttonBorderShape(.capsule)
                .controlSize(.large)
                .tint(tint)

                Button {
                    model.endFocus(markDone: false)
                } label: {
                    Text("End Session")
                        .font(.headline)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 6)
                }
                .buttonStyle(.bordered)
                .buttonBorderShape(.capsule)
                .controlSize(.large)
                .accessibilityIdentifier("endFocusButton")
            }
        }
    }
}

/// The session lengths on offer, and where the chosen one is stored.
enum FocusLength {
    static let storageKey = "focus.minutes"
    static let defaultMinutes = 25
    static let options = [15, 25, 45, 60]
}
