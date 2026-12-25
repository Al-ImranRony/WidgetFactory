import SwiftUI
import UserNotifications
import WidgetFactoryCore

struct SettingsSheet: View {
    private enum ImportState: Equatable {
        case idle
        case running
        case finished(String)
        case failed(String)
    }

    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL
    @AppStorage(FocusLength.storageKey) private var focusMinutes = FocusLength.defaultMinutes
    @State private var importState = ImportState.idle
    @State private var confirmsClearing = false
    @State private var clearedMessage: String?

    private static let repositoryURL = URL(string: "https://github.com/Al-ImranRony/WidgetFactory")!

    var body: some View {
        NavigationStack {
            Form {
                remindersSection

                Section("Focus") {
                    Picker("Session Length", selection: $focusMinutes) {
                        ForEach(FocusLength.options, id: \.self) { minutes in
                            Text("\(minutes) minutes").tag(minutes)
                        }
                    }
                }

                dataSection

                Section("About") {
                    LabeledContent("Version", value: Self.version)
                    Link(destination: Self.repositoryURL) {
                        Label("Source Code on GitHub", systemImage: "chevron.left.forwardslash.chevron.right")
                    }
                }
            }
            .navigationTitle("Settings")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
            .task {
                await model.notifications.refreshAuthorizationStatus()
            }
            .confirmationDialog("Delete all completed tasks?", isPresented: $confirmsClearing, titleVisibility: .visible) {
                Button("Delete Completed Tasks", role: .destructive) {
                    let removed = model.clearCompleted()
                    clearedMessage = removed == 1 ? "Deleted 1 task." : "Deleted \(removed) tasks."
                }
            } message: {
                Text("Your streak, the 7-day chart and time focused are worked out from completed tasks, so they will reset as well. This cannot be undone.")
            }
        }
    }

    // MARK: - Reminders

    private var remindersSection: some View {
        Section {
            LabeledContent("Notifications", value: notificationStatusText)
            switch model.notifications.authorizationStatus {
            case .notDetermined:
                Button("Allow Notifications") {
                    Task { await model.notifications.ensureAuthorized() }
                }
            case .denied:
                Button("Open Settings") {
                    if let url = URL(string: UIApplication.openNotificationSettingsURLString) {
                        openURL(url)
                    }
                }
            default:
                EmptyView()
            }
        } header: {
            Text("Reminders")
        } footer: {
            Text("Reminders arrive as notifications with Mark Done and Snooze buttons.")
        }
    }

    private var notificationStatusText: String {
        switch model.notifications.authorizationStatus {
        case .authorized, .provisional, .ephemeral: "On"
        case .denied: "Off"
        case .notDetermined: "Not Set Up"
        @unknown default: "Unknown"
        }
    }

    // MARK: - Data

    private var dataSection: some View {
        Section {
            Button {
                runImport()
            } label: {
                HStack {
                    Label("Import Sample Tasks", systemImage: "square.and.arrow.down")
                    Spacer()
                    if importState == .running {
                        ProgressView()
                    }
                }
            }
            .disabled(importState == .running)
            .accessibilityIdentifier("importSamplesButton")

            Button(role: .destructive) {
                confirmsClearing = true
            } label: {
                Label("Delete Completed Tasks", systemImage: "trash")
                    .foregroundStyle(.red)
            }
        } header: {
            Text("Data")
        } footer: {
            VStack(alignment: .leading, spacing: 4) {
                switch importState {
                case .finished(let message):
                    Text(message)
                case .failed(let message):
                    Text(message).foregroundStyle(.red)
                case .idle, .running:
                    Text("Sample tasks come from dummyjson.com. Importing again never creates duplicates.")
                }
                if let clearedMessage {
                    Text(clearedMessage)
                }
            }
        }
    }

    private func runImport() {
        importState = .running
        Task {
            switch await model.importSamples() {
            case .success(0):
                importState = .finished("You already have all the sample tasks.")
            case .success(let added):
                importState = .finished(added == 1 ? "Imported 1 task." : "Imported \(added) tasks.")
            case .failure(let error):
                importState = .failed(error.localizedDescription)
            }
        }
    }

    private static var version: String {
        let info = Bundle.main.infoDictionary
        let version = info?["CFBundleShortVersionString"] as? String ?? "–"
        let build = info?["CFBundleVersion"] as? String ?? "–"
        return "\(version) (\(build))"
    }
}

#Preview {
    SettingsSheet()
        .environment(AppModel(container: SampleData.previewContainer()))
}
