import Charts
import SwiftData
import SwiftUI
import WidgetFactoryCore

/// How the user is doing: today's progress, the last seven days and running totals.
struct InsightsSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Query private var items: [TodoItem]

    private let columns = [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)]

    private var progress: DayProgress { TodoStats.progress(for: items) }
    private var week: [DayCount] { TodoStats.dailyCompletions(for: items) }
    private var focusSeconds: Int { items.reduce(0) { $0 + $1.focusSeconds } }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    todayCard
                    LazyVGrid(columns: columns, spacing: 12) {
                        StatTile(title: "Day Streak", value: "\(TodoStats.streak(for: items))", symbol: "flame.fill", color: .orange)
                        StatTile(title: "Completed", value: "\(items.count(where: \.isCompleted))", symbol: "checkmark.circle.fill", color: .green)
                        StatTile(title: "Open", value: "\(items.count { !$0.isCompleted })", symbol: "circle.dashed", color: .blue)
                        StatTile(title: "Time Focused", value: focusText, symbol: "timer", color: .purple)
                    }
                    weekCard
                }
                .padding(20)
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle("Insights")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
    }

    private var todayCard: some View {
        HStack(spacing: 20) {
            ProgressRing(fraction: progress.fraction, lineWidth: 12, tint: Color(hex: SmartList.today.colorHex)) {
                Text(progress.fraction, format: .percent.precision(.fractionLength(0)))
                    .font(.title3.bold().monospacedDigit())
            }
            .frame(width: 96, height: 96)

            VStack(alignment: .leading, spacing: 4) {
                Text("Today")
                    .font(.headline)
                Text("\(progress.completed) of \(progress.total) done")
                    .font(.title3.weight(.semibold))
                Text(progress.isAllDone ? "Everything planned for today is finished." : "\(progress.remaining) still to go.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            Spacer(minLength: 0)
        }
        .padding(20)
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        .accessibilityElement(children: .combine)
    }

    private var weekCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Last 7 Days")
                .font(.headline)
            Text("\(week.reduce(0) { $0 + $1.count }) tasks completed")
                .font(.subheadline)
                .foregroundStyle(.secondary)

            Chart(week) { day in
                BarMark(
                    x: .value("Day", day.day, unit: .day),
                    y: .value("Completed", day.count)
                )
                .foregroundStyle(Color.accentColor.gradient)
                .cornerRadius(6)
            }
            .chartXAxis {
                AxisMarks(values: .stride(by: .day)) { _ in
                    AxisValueLabel(format: .dateTime.weekday(.abbreviated), centered: true)
                }
            }
            .chartYAxis {
                AxisMarks(position: .leading, values: .automatic(desiredCount: 4))
            }
            .frame(height: 200)
            .accessibilityLabel("Tasks completed per day over the last seven days")
        }
        .padding(20)
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
    }

    private var focusText: String {
        Duration.seconds(focusSeconds).formatted(.units(allowed: [.hours, .minutes], width: .narrow))
    }
}

private struct StatTile: View {
    let title: String
    let value: String
    let symbol: String
    let color: Color

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Image(systemName: symbol)
                .font(.title3)
                .foregroundStyle(color)
            Text(value)
                .font(.title2.bold().monospacedDigit())
            Text(title)
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        .accessibilityElement(children: .combine)
    }
}

#Preview {
    InsightsSheet()
        .modelContainer(SampleData.previewContainer())
}
