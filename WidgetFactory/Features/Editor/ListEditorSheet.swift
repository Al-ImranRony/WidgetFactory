import SwiftUI
import WidgetFactoryCore

/// The sheet for making a list or changing an existing one's name, symbol and colour.
struct ListEditorSheet: View {
    /// The list being edited, or `nil` to make a new one.
    let list: TodoList?

    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var name: String
    @State private var symbol: String
    @State private var colorHex: String
    @FocusState private var nameFocused: Bool

    private let swatchColumns = [GridItem(.adaptive(minimum: 44), spacing: 12)]

    init(list: TodoList?) {
        self.list = list
        _name = State(initialValue: list?.name ?? "")
        _symbol = State(initialValue: list?.symbol ?? ListPalette.defaultSymbol)
        _colorHex = State(initialValue: list?.colorHex ?? ListPalette.colors[0])
    }

    private var trimmedName: String {
        name.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    VStack(spacing: 16) {
                        IconBadge(symbol: symbol, color: Color(hex: colorHex), size: 76)
                        TextField("List Name", text: $name)
                            .font(.title3.weight(.semibold))
                            .multilineTextAlignment(.center)
                            .focused($nameFocused)
                            .submitLabel(.done)
                            .accessibilityIdentifier("listNameField")
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 8)
                }

                Section("Color") {
                    LazyVGrid(columns: swatchColumns, spacing: 12) {
                        ForEach(ListPalette.colors, id: \.self) { hex in
                            Button {
                                colorHex = hex
                            } label: {
                                Circle()
                                    .fill(Color(hex: hex))
                                    .frame(width: 36, height: 36)
                                    .padding(4)
                                    .overlay {
                                        Circle().strokeBorder(Color.primary.opacity(hex == colorHex ? 0.6 : 0), lineWidth: 2.5)
                                    }
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel("Color \(hex)")
                            .accessibilityAddTraits(hex == colorHex ? .isSelected : [])
                        }
                    }
                    .padding(.vertical, 4)
                }

                Section("Symbol") {
                    LazyVGrid(columns: swatchColumns, spacing: 12) {
                        ForEach(ListPalette.symbols, id: \.self) { name in
                            Button {
                                symbol = name
                            } label: {
                                Image(systemName: name)
                                    .font(.body.weight(.medium))
                                    .frame(width: 44, height: 44)
                                    .foregroundStyle(name == symbol ? Color.white : Color.primary)
                                    .background(
                                        name == symbol ? Color(hex: colorHex) : Color(.tertiarySystemFill),
                                        in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel(name)
                            .accessibilityAddTraits(name == symbol ? .isSelected : [])
                        }
                    }
                    .padding(.vertical, 4)
                }
            }
            .navigationTitle(list == nil ? "New List" : "Edit List")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save", action: save)
                        .disabled(trimmedName.isEmpty)
                        .accessibilityIdentifier("saveListButton")
                }
            }
            .onAppear {
                nameFocused = list == nil
            }
        }
    }

    private func save() {
        if let list {
            model.updateList(list, name: trimmedName, symbol: symbol, colorHex: colorHex)
        } else {
            model.addList(name: trimmedName, symbol: symbol, colorHex: colorHex)
        }
        dismiss()
    }
}

#Preview {
    ListEditorSheet(list: nil)
        .environment(AppModel(container: SampleData.previewContainer()))
}
