import ActivityKit
import AppIntents
import SwiftUI
import WidgetFactoryCore
import WidgetKit

/// A focus session on the Lock Screen and in the Dynamic Island.
struct FocusLiveActivity: Widget {
    /// Bright enough to read on the Dynamic Island's black background, whatever the list's colour.
    private static let islandTint = Color(hex: "#5EE6A8")

    var body: some WidgetConfiguration {
        ActivityConfiguration(for: FocusActivityAttributes.self) { context in
            FocusLockScreenView(context: context)
                .widgetURL(Self.url(for: context))
        } dynamicIsland: { context in
            DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    Label("Focus", systemImage: "timer")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(Self.islandTint)
                }
                DynamicIslandExpandedRegion(.trailing) {
                    FocusCountdown(state: context.state, isStale: context.isStale)
                        .font(.title3.weight(.semibold).monospacedDigit())
                        .multilineTextAlignment(.trailing)
                }
                DynamicIslandExpandedRegion(.center) {
                    Text(context.attributes.title)
                        .font(.headline)
                        .lineLimit(1)
                }
                DynamicIslandExpandedRegion(.bottom) {
                    VStack(spacing: 10) {
                        FocusProgressBar(state: context.state)
                            .tint(Self.islandTint)
                        FocusActions()
                    }
                }
            } compactLeading: {
                Image(systemName: "timer")
                    .foregroundStyle(Self.islandTint)
            } compactTrailing: {
                FocusCountdown(state: context.state, isStale: context.isStale)
                    .monospacedDigit()
                    .frame(maxWidth: 48)
            } minimal: {
                Image(systemName: "timer")
                    .foregroundStyle(Self.islandTint)
            }
            .widgetURL(Self.url(for: context))
            .keylineTint(Self.islandTint)
        }
    }

    private static func url(for context: ActivityViewContext<FocusActivityAttributes>) -> URL? {
        UUID(uuidString: context.attributes.itemID).map { DeepLink.focus($0).url }
    }
}

private struct FocusLockScreenView: View {
    let context: ActivityViewContext<FocusActivityAttributes>

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline) {
                Label("Focus", systemImage: "timer")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
                Spacer()
                FocusCountdown(state: context.state, isStale: context.isStale)
                    .font(.title2.bold().monospacedDigit())
                    .multilineTextAlignment(.trailing)
            }
            Text(context.attributes.title)
                .font(.headline)
                .lineLimit(1)
            FocusProgressBar(state: context.state)
                .tint(Color(hex: context.attributes.colorHex))
            FocusActions()
        }
        .padding(16)
    }
}

/// The time left, counting down on its own without the app running.
private struct FocusCountdown: View {
    let state: FocusActivityAttributes.ContentState
    let isStale: Bool

    var body: some View {
        if isStale || state.endsAt <= state.startedAt {
            Text("Time's up")
        } else {
            Text(timerInterval: state.startedAt...state.endsAt, countsDown: true)
        }
    }
}

private struct FocusProgressBar: View {
    let state: FocusActivityAttributes.ContentState

    var body: some View {
        if state.endsAt > state.startedAt {
            ProgressView(timerInterval: state.startedAt...state.endsAt, countsDown: false)
                .labelsHidden()
                .accessibilityLabel("Session progress")
        }
    }
}

/// The two buttons on the Live Activity. Both run in the app, in the background.
private struct FocusActions: View {
    var body: some View {
        HStack(spacing: 10) {
            Button(intent: EndFocusIntent(markDone: true)) {
                Label("Done", systemImage: "checkmark")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .tint(.green)

            Button(intent: EndFocusIntent(markDone: false)) {
                Text("End")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.bordered)
        }
        .font(.subheadline.weight(.semibold))
    }
}
