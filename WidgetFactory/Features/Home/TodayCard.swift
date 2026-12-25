import SwiftUI
import WidgetFactoryCore

/// The large card at the top of the home screen: what is left today, and how far along the day is.
struct TodayCard: View {
    let progress: DayProgress
    let streak: Int

    var body: some View {
        HStack(spacing: 16) {
            VStack(alignment: .leading, spacing: 6) {
                Label(SmartList.today.title, systemImage: SmartList.today.symbol)
                    .font(.subheadline.weight(.semibold))
                    .opacity(0.9)
                Text(headline)
                    .font(.title.bold())
                    .contentTransition(.numericText())
                Text(detail)
                    .font(.subheadline)
                    .opacity(0.85)
                if streak > 0 {
                    Label("\(streak)-day streak", systemImage: "flame.fill")
                        .font(.caption.weight(.semibold))
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background(.white.opacity(0.18), in: Capsule())
                        .padding(.top, 4)
                }
            }
            Spacer(minLength: 0)
            ProgressRing(fraction: progress.fraction, lineWidth: 10, tint: .white, track: .white.opacity(0.25)) {
                Text(progress.fraction, format: .percent.precision(.fractionLength(0)))
                    .font(.headline.monospacedDigit())
            }
            .frame(width: 88, height: 88)
        }
        .padding(20)
        .foregroundStyle(.white)
        .background(
            LinearGradient(
                colors: [Color(hex: "#026C47"), Color(hex: "#0C8F62")],
                startPoint: .topLeading, endPoint: .bottomTrailing),
            in: RoundedRectangle(cornerRadius: 24, style: .continuous)
        )
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isButton)
    }

    private var headline: String {
        if progress.total == 0 { return "Nothing planned" }
        if progress.isAllDone { return "All done" }
        return progress.remaining == 1 ? "1 task left" : "\(progress.remaining) tasks left"
    }

    private var detail: String {
        if progress.total == 0 { return "Add a task due today to get going." }
        return "\(progress.completed) of \(progress.total) completed"
    }
}

/// One of the four smaller smart-list cards.
struct SmartListCard: View {
    let list: SmartList
    let count: Int

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                IconBadge(symbol: list.symbol, color: Color(hex: list.colorHex))
                Spacer()
                Text(count, format: .number)
                    .font(.title.bold().monospacedDigit())
                    .contentTransition(.numericText())
            }
            Text(list.title)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.secondary)
        }
        .padding(16)
        .background(
            Color(.secondarySystemGroupedBackground),
            in: RoundedRectangle(cornerRadius: 20, style: .continuous)
        )
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(list.title), \(count) open")
        .accessibilityAddTraits(.isButton)
    }
}

#Preview {
    VStack(spacing: 12) {
        TodayCard(progress: DayProgress(completed: 2, total: 5), streak: 3)
        HStack(spacing: 12) {
            SmartListCard(list: .starred, count: 2)
            SmartListCard(list: .scheduled, count: 6)
        }
    }
    .padding()
    .background(Color(.systemGroupedBackground))
}
