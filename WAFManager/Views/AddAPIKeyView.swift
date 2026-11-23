import SwiftUI

struct AddAPIKeyView: View {
    @Environment(\.dismiss) private var dismiss

    @State private var name = ""
    @State private var apiID = ""
    @State private var apiKey = ""
    @State private var testMessage: String?
    @State private var errorMessage: String?
    @State private var validatedAPIID: String?
    @State private var validatedAPIKey: String?
    @State private var isTesting = false
    @State private var isSaving = false

    var onSave: (String, String, String) throws -> Void
    var onTestConnection: (String, String) async -> Result<Void, ImpervaError>
    var onSelectDestination: (AppDestination) -> Void
    var onWAFManagerTap: () -> Void
    var onAPIKeysTap: () -> Void

    private var isValid: Bool {
        !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty &&
        !apiID.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty &&
        !apiKey.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    private var isCurrentInputValidated: Bool {
        validatedAPIID == apiID && validatedAPIKey == apiKey
    }

    var body: some View {
        Form {
            NavigationBanner(
                breadcrumbs: [
                    NavigationBreadcrumb(title: "API Keys", destination: .apiKeys),
                    NavigationBreadcrumb(title: "Add API Key", destination: nil)
                ],
                onSelectDestination: onSelectDestination,
                onWAFManagerTap: onWAFManagerTap,
                onAPIKeysTap: onAPIKeysTap
            )
            .listRowInsets(EdgeInsets())

            Section("Connection") {
                TextField("Name", text: $name)
                    .textInputAutocapitalization(.words)
                    .accessibilityIdentifier("add.name")
                TextField("API ID", text: $apiID)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .accessibilityIdentifier("add.apiID")
                APIKeyField(
                    title: "API Key",
                    apiKey: $apiKey
                )
                .accessibilityIdentifier("add.apiKey")
            }

            Section("Actions") {
                Button("Save") {
                    guard isCurrentInputValidated else {
                        errorMessage = "Please test this API ID and API Key before saving."
                        return
                    }

                    isSaving = true
                    do {
                        try onSave(name, apiID, apiKey)
                        apiKey = ""
                        dismiss()
                    } catch {
                        errorMessage = error.localizedDescription
                    }
                    isSaving = false
                }
                .disabled(!isValid || isSaving || isTesting)
                .accessibilityIdentifier("add.save")

                Button("Cancel") {
                    apiKey = ""
                    dismiss()
                }
                .accessibilityIdentifier("add.cancel")

                Button("Test Connection") {
                    guard !isTesting else { return }
                    isTesting = true
                    errorMessage = nil
                    testMessage = "Testing connection..."

                    Task {
                        let result = await onTestConnection(apiID, apiKey)
                        await MainActor.run {
                            switch result {
                            case .success:
                                validatedAPIID = apiID
                                validatedAPIKey = apiKey
                                testMessage = "Connection successful."
                            case .failure(let error):
                                validatedAPIID = nil
                                validatedAPIKey = nil
                                testMessage = nil
                                errorMessage = error.localizedDescription
                            }
                            isTesting = false
                        }
                    }
                }
                .disabled(!isValid || isSaving || isTesting)
                .accessibilityIdentifier("add.test")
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
        }
        .navigationBarBackButtonHidden(true)
        .onChange(of: apiID) {
            validatedAPIID = nil
            validatedAPIKey = nil
            testMessage = nil
        }
        .onChange(of: apiKey) {
            validatedAPIID = nil
            validatedAPIKey = nil
            testMessage = nil
        }
        .onDisappear {
            apiKey = ""
        }
    }
}
