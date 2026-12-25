import SwiftData
import SwiftUI
import WidgetFactoryCore

/// The sheet for creating a task or editing an existing one.
struct TodoEditorSheet: View {
    enum Mode {
        /// A new task, pre-filled for the list it was started from.
        case new(ListSource?)
        case edit(TodoItem)
    }

    let mode: Mode

    @Environment(AppModel.self) private var model
    @Environment(AppRouter.self) private var router
    @Environment(\.dismiss) private var dismiss
    @Query(sort: \TodoList.createdAt) private var lists: [TodoList]
    @State private var draft: TodoDraft
    @State private var confirmsDeletion = false
    /// Set just before the task is deleted. The sheet stays on screen while it animates away, and
    /// must not read a deleted model in that time.
    @State private var isDeleted = false
    @FocusState private var titleFocused: Bool

    init(mode: Mode) {
        self.mode = mode
        switch mode {
        case .new(let source): _draft = State(initialValue: TodoDraft(defaultsFor: source))
        case .edit(let item): _draft = State(initialValue: TodoDraft(item: item))
        }
    }

    private var existingItem: TodoItem? {
        if case .edit(let item) = mode { item } else { nil }
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Title", text: $draft.title, axis: .vertical)
                        .font(.title3.weight(.medium))
                        .focused($titleFocused)
                        .accessibilityIdentifier("taskTitleField")
                    TextField("Notes", text: $draft.notes, axis: .vertical)
                        .lineLimit(2...6)
                }

                Section {
                    Toggle(isOn: $draft.hasDueDate.animation()) {
                        Label("Due Date", systemImage: "calendar")
                    }
                    if draft.hasDueDate {
                        DatePicker("Due", selection: $draft.dueDate, displayedComponents: .date)
                    }
                    Toggle(isOn: $draft.hasReminder.animation()) {
                        Label("Reminder", systemImage: "bell")
                    }
                    if draft.hasReminder {
                        DatePicker("Remind Me", selection: $draft.reminderDate)
                    }
                } footer: {
                    if draft.hasReminder, model.notifications.authorizationStatus == .denied {
                        Text("Notifications are turned off for this app, so the reminder will not appear. You can turn them on in Settings.")
                    }
                }

                Section {
                    Picker(selection: $draft.priority) {
                        ForEach(Priority.allCases) { priority in
                            Text(priority.title).tag(priority)
                        }
                    } label: {
                        Label("Priority", systemImage: "exclamationmark.2")
                    }
                    Toggle(isOn: $draft.isStarred) {
                        Label("Starred", systemImage: "star")
                    }
                    Picker(selection: $draft.listID) {
                        Text("None").tag(UUID?.none)
                        ForEach(lists) { list in
                            Label(list.name, systemImage: list.symbol).tag(UUID?.some(list.id))
                        }
                    } label: {
                        Label("List", systemImage: "folder")
                    }
                }

                if let item = existingItem, !isDeleted {
                    existingItemSections(item)
                }
            }
            .navigationTitle(existingItem == nil ? "New Task" : "Task")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save", action: saveAndDismiss)
                        .disabled(!draft.isValid)
                        .accessibilityIdentifier("saveTaskButton")
                }
            }
            .onAppear {
                titleFocused = existingItem == nil
            }
            .confirmationDialog("Delete this task?", isPresented: $confirmsDeletion, titleVisibility: .visible) {
                Button("Delete Task", role: .destructive) {
                    if let existingItem {
                        isDeleted = true
                        model.delete(existingItem)
                    }
                    dismiss()
                }
            }
        }
    }

    @ViewBuilder
    private func existingItemSections(_ item: TodoItem) -> some View {
        Section {
            Button(item.isCompleted ? "Reopen Task" : "Mark as Done", systemImage: item.isCompleted ? "arrow.uturn.left" : "checkmark.circle") {
                save()
                model.toggle(item)
                dismiss()
            }
            if !item.isCompleted {
                Button("Start Focus Session", systemImage: "timer") {
                    save()
                    router.sheet = .focus(item.id)
                }
            }
            if item.focusSeconds > 0 {
                LabeledContent("Time Focused") {
                    Text(Duration.seconds(item.focusSeconds), format: .units(allowed: [.hours, .minutes], width: .abbreviated))
                }
            }
        }

        Section {
            Button(role: .destructive) {
                confirmsDeletion = true
            } label: {
                Label("Delete Task", systemImage: "trash")
                    .foregroundStyle(.red)
            }
        }
    }

    private func save() {
        guard draft.isValid else { return }
        if let existingItem {
            model.update(existingItem, with: draft)
        } else {
            model.add(draft)
        }
    }

    private func saveAndDismiss() {
        save()
        dismiss()
    }
}

#Preview("New") {
    let container = SampleData.previewContainer()
    TodoEditorSheet(mode: .new(.smart(.today)))
        .environment(AppModel(container: container))
        .environment(AppRouter())
        .modelContainer(container)
}
