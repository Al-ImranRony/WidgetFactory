import SwiftData
import SwiftUI
import WidgetFactoryCore

/// The home screen: today's progress, the smart lists and the user's own lists.
struct HomeView: View {
    @Environment(AppModel.self) private var model
    @Environment(AppRouter.self) private var router
    @Query private var items: [TodoItem]
    @Query(sort: \TodoList.createdAt) private var lists: [TodoList]
    @State private var listPendingDeletion: PendingListDeletion?

    private let columns = [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)]
    private let gridLists: [SmartList] = [.starred, .scheduled, .reminders, .all]

    var body: some View {
        // Reading the day stamp makes this view redraw when the date changes.
        let _ = model.dayStamp

        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                header

                NavigationLink(value: ListSource.smart(.today)) {
                    TodayCard(progress: TodoStats.progress(for: items), streak: TodoStats.streak(for: items))
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("smartList-today")

                LazyVGrid(columns: columns, spacing: 12) {
                    ForEach(gridLists) { list in
                        NavigationLink(value: ListSource.smart(list)) {
                            SmartListCard(list: list, count: items.count { list.contains($0) })
                        }
                        .buttonStyle(.plain)
                        .accessibilityIdentifier("smartList-\(list.rawValue)")
                    }
                }

                myLists
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 24)
        }
        .background(Color(.systemGroupedBackground))
        .safeAreaInset(edge: .bottom) { newTaskButton }
        .toolbar {
            ToolbarItemGroup(placement: .topBarTrailing) {
                Button("Insights", systemImage: "chart.bar.xaxis") {
                    router.sheet = .insights
                }
                Button("Settings", systemImage: "person.crop.circle") {
                    router.sheet = .settings
                }
            }
        }
        .toolbarTitleDisplayMode(.inline)
        .confirmationDialog(
            deletionTitle,
            isPresented: Binding(
                get: { listPendingDeletion != nil },
                set: { if !$0 { listPendingDeletion = nil } }
            ),
            titleVisibility: .visible,
            presenting: listPendingDeletion
        ) { pending in
            Button("Delete List", role: .destructive) {
                guard let list = lists.first(where: { $0.id == pending.id }) else { return }
                withAnimation { model.deleteList(list) }
            }
        } message: { pending in
            Text(ListDeletion.message(taskCount: pending.taskCount))
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(Date.now, format: .dateTime.weekday(.wide).day().month(.wide))
                .font(.footnote.weight(.semibold))
                .foregroundStyle(.secondary)
                .textCase(.uppercase)
            Text(Brand.title)
                .font(.brand(40, relativeTo: .largeTitle))
                .tracking(5)
                .accessibilityLabel("Daily Do")
                .accessibilityAddTraits(.isHeader)
        }
    }

    private var myLists: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("My Lists")
                    .font(.title3.bold())
                    .accessibilityAddTraits(.isHeader)
                Spacer()
                Button("New List", systemImage: "plus") {
                    router.sheet = .newList
                }
                .labelStyle(.iconOnly)
                .font(.title3)
                .accessibilityIdentifier("newListButton")
            }

            if lists.isEmpty {
                Button {
                    router.sheet = .newList
                } label: {
                    Label("Make a list to group related tasks", systemImage: "folder.badge.plus")
                        .font(.subheadline)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(16)
                        .background(
                            Color(.secondarySystemGroupedBackground),
                            in: RoundedRectangle(cornerRadius: 20, style: .continuous))
                }
                .buttonStyle(.plain)
                .foregroundStyle(.secondary)
            } else {
                VStack(spacing: 0) {
                    ForEach(lists) { list in
                        NavigationLink(value: ListSource.custom(list.id)) {
                            ListRow(list: list)
                        }
                        .buttonStyle(.plain)
                        .contextMenu {
                            Button("Edit List", systemImage: "pencil") {
                                router.sheet = .editList(list.id)
                            }
                            Button("Delete List", systemImage: "trash", role: .destructive) {
                                listPendingDeletion = PendingListDeletion(
                                    id: list.id, name: list.name, taskCount: list.items.count)
                            }
                        }
                        if list.id != lists.last?.id {
                            Divider().padding(.leading, 64)
                        }
                    }
                }
                .background(
                    Color(.secondarySystemGroupedBackground),
                    in: RoundedRectangle(cornerRadius: 20, style: .continuous))
            }
        }
    }

    private var newTaskButton: some View {
        Button {
            router.sheet = .newItem(nil)
        } label: {
            Label("New Task", systemImage: "plus")
                .font(.headline)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 6)
        }
        .buttonStyle(.borderedProminent)
        .buttonBorderShape(.capsule)
        .controlSize(.large)
        .shadow(color: .accentColor.opacity(0.3), radius: 12, y: 6)
        .padding(.horizontal, 20)
        .padding(.top, 28)
        .padding(.bottom, 8)
        .background {
            LinearGradient(
                stops: [
                    .init(color: Color(.systemGroupedBackground).opacity(0), location: 0),
                    .init(color: Color(.systemGroupedBackground), location: 0.45),
                ],
                startPoint: .top, endPoint: .bottom
            )
            .ignoresSafeArea(edges: .bottom)
            .allowsHitTesting(false)
        }
        .accessibilityIdentifier("newTaskButton")
    }

    private var deletionTitle: String {
        "Delete “\(listPendingDeletion?.name ?? "")”?"
    }
}

/// What the confirmation dialog needs to know about a list. It is a copy, so the dialog never
/// reads the list itself after it has been deleted.
struct PendingListDeletion {
    let id: UUID
    let name: String
    let taskCount: Int
}

/// The wording used wherever a list is about to be deleted.
enum ListDeletion {
    static func message(taskCount: Int) -> String {
        switch taskCount {
        case 0: "This list is empty."
        case 1: "The task in this list will be deleted too."
        default: "The \(taskCount) tasks in this list will be deleted too."
        }
    }
}

#Preview {
    let container = SampleData.previewContainer()
    NavigationStack {
        HomeView()
    }
    .environment(AppModel(container: container))
    .environment(AppRouter())
    .modelContainer(container)
}
