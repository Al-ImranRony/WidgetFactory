import SwiftData
import SwiftUI
import WidgetFactoryCore

/// The tasks of one list, smart or custom.
struct TodoListScreen: View {
    let source: ListSource

    @Environment(AppModel.self) private var model
    @Environment(AppRouter.self) private var router
    @Environment(\.dismiss) private var dismiss
    @Query private var allItems: [TodoItem]
    @Query private var lists: [TodoList]
    @AppStorage("list.sort") private var sortRaw = TodoSort.smart.rawValue
    @AppStorage("list.showsCompleted") private var showsCompleted = true
    @State private var searchText = ""
    @State private var quickTitle = ""
    @State private var confirmsListDeletion = false
    @FocusState private var quickAddFocused: Bool

    var body: some View {
        // Reading the day stamp makes this view redraw when the date changes.
        let _ = model.dayStamp

        List {
            if sort == .smart {
                ForEach(TodoGrouping.sections(for: openItems)) { section in
                    Section {
                        rows(section.items)
                    } header: {
                        Text(section.kind.title)
                            .foregroundStyle(section.kind == .overdue ? Color.red : Color.secondary)
                            // iOS 18 capitalises list headers; keep them as written on every version.
                            .textCase(nil)
                    }
                }
            } else if !openItems.isEmpty {
                Section {
                    rows(sort.sorted(openItems))
                }
            }

            if showsCompleted, !completedItems.isEmpty {
                Section {
                    rows(completedItems)
                } header: {
                    Text("Completed")
                        .textCase(nil)
                }
            }
        }
        .listStyle(.insetGrouped)
        .animation(.snappy, value: allItems.map(\.isCompleted))
        .overlay {
            if isEmpty {
                emptyState
            }
        }
        .navigationTitle(descriptor?.title ?? "")
        .searchable(text: $searchText, placement: .navigationBarDrawer(displayMode: .automatic), prompt: "Search tasks")
        .safeAreaInset(edge: .bottom) { quickAddBar }
        .toolbar { toolbar }
        .confirmationDialog(
            "Delete “\(descriptor?.title ?? "")”?",
            isPresented: $confirmsListDeletion,
            titleVisibility: .visible
        ) {
            Button("Delete List", role: .destructive, action: deleteList)
        } message: {
            Text(ListDeletion.message(taskCount: customList?.items.count ?? 0))
        }
        .onChange(of: descriptor == nil) { _, isGone in
            // The list was deleted while this screen was showing it.
            if isGone { dismiss() }
        }
    }

    // MARK: - Data

    private var sort: TodoSort {
        TodoSort(rawValue: sortRaw) ?? .smart
    }

    private var customList: TodoList? {
        guard case .custom(let id) = source else { return nil }
        return lists.first { $0.id == id }
    }

    private var descriptor: ListDescriptor? {
        switch source {
        case .smart(let list): ListDescriptor(list)
        case .custom: customList.map(ListDescriptor.init)
        }
    }

    private var tint: Color {
        Color(hex: descriptor?.colorHex ?? "")
    }

    private var openItems: [TodoItem] {
        allItems.filter { source.contains($0) && matchesSearch($0) }
    }

    private var completedItems: [TodoItem] {
        sort.sorted(allItems.filter { source.containsCompleted($0) && matchesSearch($0) })
    }

    private var isEmpty: Bool {
        openItems.isEmpty && (!showsCompleted || completedItems.isEmpty)
    }

    private func matchesSearch(_ item: TodoItem) -> Bool {
        let query = searchText.trimmingCharacters(in: .whitespaces)
        guard !query.isEmpty else { return true }
        return item.title.localizedCaseInsensitiveContains(query)
            || item.notes.localizedCaseInsensitiveContains(query)
    }

    // MARK: - Rows

    @ViewBuilder
    private func rows(_ items: [TodoItem]) -> some View {
        ForEach(items) { item in
            TodoRow(
                item: item,
                showsListName: customList == nil,
                tint: tint,
                onToggle: { model.toggle(item) },
                onStar: { model.toggleStar(item) }
            )
            .contentShape(Rectangle())
            .onTapGesture {
                router.sheet = .editItem(item.id)
            }
            .swipeActions(edge: .trailing) {
                Button("Delete", systemImage: "trash", role: .destructive) {
                    model.delete(item)
                }
            }
            .swipeActions(edge: .leading) {
                Button(item.isCompleted ? "Reopen" : "Done", systemImage: item.isCompleted ? "arrow.uturn.left" : "checkmark") {
                    model.toggle(item)
                }
                .tint(.green)
            }
            .contextMenu {
                Button("Edit", systemImage: "pencil") {
                    router.sheet = .editItem(item.id)
                }
                Button(item.isStarred ? "Remove Star" : "Star", systemImage: item.isStarred ? "star.slash" : "star") {
                    model.toggleStar(item)
                }
                if !item.isCompleted {
                    Button("Start Focus Session", systemImage: "timer") {
                        router.sheet = .focus(item.id)
                    }
                }
                Button("Delete", systemImage: "trash", role: .destructive) {
                    model.delete(item)
                }
            }
            .accessibilityAction(named: "Edit") {
                router.sheet = .editItem(item.id)
            }
        }
    }

    // MARK: - Chrome

    @ViewBuilder
    private var emptyState: some View {
        if !searchText.trimmingCharacters(in: .whitespaces).isEmpty {
            ContentUnavailableView.search(text: searchText)
        } else {
            ContentUnavailableView {
                Label("Nothing Here", systemImage: descriptor?.symbol ?? "checklist")
            } description: {
                Text(emptyMessage)
            }
        }
    }

    private var emptyMessage: String {
        switch source {
        case .smart(.today): "Nothing is due today. Enjoy it, or add something below."
        case .smart(.starred): "Star a task to keep it in view."
        case .smart(.scheduled): "Tasks with a due date show up here."
        case .smart(.reminders): "Tasks with a reminder show up here."
        case .smart(.all): "Add your first task below."
        case .custom: "This list has no open tasks. Add one below."
        }
    }

    private var quickAddBar: some View {
        HStack(spacing: 10) {
            Image(systemName: "plus.circle.fill")
                .font(.title3)
                .foregroundStyle(tint)
                .accessibilityHidden(true)
            TextField("Add a task", text: $quickTitle)
                .focused($quickAddFocused)
                .submitLabel(.done)
                .onSubmit(quickAdd)
                .accessibilityIdentifier("quickAddField")
            if !quickTitle.trimmingCharacters(in: .whitespaces).isEmpty {
                Button("Add", action: quickAdd)
                    .fontWeight(.semibold)
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .background(Color(.secondarySystemGroupedBackground), in: Capsule())
        .shadow(color: .black.opacity(0.12), radius: 10, y: 3)
        .padding(.horizontal, 16)
        .padding(.bottom, 8)
    }

    @ToolbarContentBuilder
    private var toolbar: some ToolbarContent {
        ToolbarItem(placement: .topBarTrailing) {
            Menu("Options", systemImage: "ellipsis.circle") {
                Picker("Sort By", selection: $sortRaw) {
                    ForEach(TodoSort.allCases) { sort in
                        Text(sort.title).tag(sort.rawValue)
                    }
                }
                Toggle("Show Completed", isOn: $showsCompleted)
                if case .custom(let id) = source {
                    Divider()
                    Button("Edit List", systemImage: "pencil") {
                        router.sheet = .editList(id)
                    }
                    Button("Delete List", systemImage: "trash", role: .destructive) {
                        confirmsListDeletion = true
                    }
                }
            }
        }
        ToolbarItem(placement: .topBarTrailing) {
            Button("New Task", systemImage: "plus") {
                router.sheet = .newItem(source)
            }
        }
    }

    // MARK: - Actions

    private func quickAdd() {
        let title = quickTitle.trimmingCharacters(in: .whitespaces)
        guard !title.isEmpty else { return }
        model.quickAdd(title: title, in: source)
        quickTitle = ""
        // Keep the keyboard up so several tasks can be typed in a row.
        quickAddFocused = true
    }

    private func deleteList() {
        guard let customList else { return }
        model.deleteList(customList)
    }
}

#Preview {
    let container = SampleData.previewContainer()
    NavigationStack {
        TodoListScreen(source: .smart(.all))
    }
    .environment(AppModel(container: container))
    .environment(AppRouter())
    .modelContainer(container)
}
