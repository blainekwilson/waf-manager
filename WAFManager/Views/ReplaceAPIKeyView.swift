import SwiftUI

struct ReplaceAPIKeyView: View {
    @Bindable var manager: APIConnectionManager
    @Environment(\.dismiss) private var dismiss

    let connectionID: UUID
    var onSelectDestination: (AppDestination) -> Void
    var onWAFManagerTap: () -> Void
    var onAPIKeysTap: () -> Void

    @State private var newAPIKey = ""
    @State private var testMessage: String?
    @State private var errorMessage: String?
    @State private var validatedAPIKey: String?
    @State private var isTesting = false
    @State private var isSaving = false

    private var connection: APIConnection? {
        manager.connection(withID: connectionID)
    }

    private var isValid: Bool {
        !newAPIKey.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    var body: some View {
        Form {
            NavigationBanner(
                breadcrumbs: [
                    NavigationBreadcrumb(title: "API Keys", destination: .apiKeys),
                    NavigationBreadcrumb(title: "Manage API Key", destination: .manageAPIKey(connectionID)),
                    NavigationBreadcrumb(title: "Replace API Key", destination: nil)
                ],
                onSelectDestination: onSelectDestination,
                onWAFManagerTap: onWAFManagerTap,
                onAPIKeysTap: onAPIKeysTap
            )
            .listRowInsets(EdgeInsets())

            if let connection {
                Section("Connection") {
                    LabeledContent("Name", value: connection.name)
                    LabeledContent("API ID", value: connection.apiID)
                }

                Section("Replacement") {
                    APIKeyField(
                        title: "Replacement API Key",
                        apiKey: $newAPIKey
                    )
                    .accessibilityIdentifier("replace.apiKey")
                }

                Section("Actions") {
                    Button("Test Connection") {
                        guard !isTesting else { return }
                        isTesting = true
                        errorMessage = nil
                        testMessage = "Testing connection..."

                        Task {
                            let result = await manager.validateReplacementAPIKey(connectionID: connectionID, apiKey: newAPIKey)
                            await MainActor.run {
                                switch result {
                                case .success:
                                    validatedAPIKey = newAPIKey
                                    testMessage = "Connection successful."
                                case .failure(let error):
                                    validatedAPIKey = nil
                                    testMessage = nil
                                    errorMessage = error.localizedDescription
                                }
                                isTesting = false
                            }
                        }
                    }
                    .disabled(!isValid || isTesting || isSaving)
                    .accessibilityIdentifier("replace.test")

                    Button("Save") {
                        guard validatedAPIKey == newAPIKey else {
                            errorMessage = "Please test this replacement API key before saving."
                            return
                        }

                        isSaving = true
                        do {
                            try manager.replaceAPIKey(id: connectionID, newAPIKey: newAPIKey)
                            validatedAPIKey = nil
                            newAPIKey = ""
                            isSaving = false
                            dismiss()
                        } catch {
                            isSaving = false
                            errorMessage = error.localizedDescription
                        }
                    }
                    .disabled(!isValid || isTesting || isSaving)
                    .accessibilityIdentifier("replace.save")

                    Button("Cancel") {
                        validatedAPIKey = nil
                        newAPIKey = ""
                        dismiss()
                    }
                    .accessibilityIdentifier("replace.cancel")
                }

                if let testMessage {
                    Section {
                        Text(testMessage)
                            .foregroundStyle(.secondary)
                    }
                }

                if let errorMessage {
                    Section {
                        Text(errorMessage)
                            .foregroundStyle(.red)
                    }
                }
            } else {
                Section {
                    Text("Connection not found.")
                }
            }
        }
        .navigationBarBackButtonHidden(true)
        .onChange(of: newAPIKey) {
            validatedAPIKey = nil
            testMessage = nil
        }
        .onDisappear {
            validatedAPIKey = nil
            newAPIKey = ""
        }
    }
}
