import SwiftUI

struct AddAPIKeyView: View {
    @Environment(\.dismiss) private var dismiss

    @State private var name = ""
    @State private var apiID = ""
    @State private var apiKey = ""
    @State private var testMessage: String?
    @State private var errorMessage: String?
    @State private var isSaving = false

    var onSave: (String, String, String) throws -> Void
    var onSelectDestination: (AppDestination) -> Void
    var onWAFManagerTap: () -> Void
    var onAPIKeysTap: () -> Void

    private var isValid: Bool {
        !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty &&
        !apiID.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty &&
        !apiKey.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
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
                SecureField("API Key", text: $apiKey)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .accessibilityIdentifier("add.apiKey")
            }

            Section("Actions") {
                Button("Save") {
                    isSaving = true
                    defer { isSaving = false }

                    do {
                        try onSave(name, apiID, apiKey)
                        apiKey = ""
                        dismiss()
                    } catch {
                        errorMessage = error.localizedDescription
                    }
                }
                .disabled(!isValid || isSaving)
                .accessibilityIdentifier("add.save")

                Button("Cancel") {
                    apiKey = ""
                    dismiss()
                }
                .accessibilityIdentifier("add.cancel")

                Button("Test Connection") {
                    testMessage = "Live connection testing will be available in 0.1.0-alpha.3."
                }
                .disabled(!isValid)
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
        .onDisappear {
            apiKey = ""
        }
    }
}
