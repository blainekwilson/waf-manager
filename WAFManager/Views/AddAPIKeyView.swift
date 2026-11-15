import SwiftUI

struct AddAPIKeyView: View {
    @Environment(\.dismiss) private var dismiss

    @State private var name = ""
    @State private var apiID = ""
    @State private var apiKey = ""
    @State private var testMessage: String?

    var tester: ConnectionTesting
    var onSave: (String, String, String) -> Void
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
                TextField("API ID", text: $apiID)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                SecureField("API Key", text: $apiKey)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
            }

            Section("Actions") {
                Button("Save") {
                    onSave(name, apiID, apiKey)
                    dismiss()
                }
                .disabled(!isValid)

                Button("Cancel") {
                    dismiss()
                }

                Button("Test Connection") {
                    Task {
                        let isSuccess = await tester.testConnection(apiID: apiID, apiKey: apiKey)
                        testMessage = isSuccess ? "Connection test succeeded." : "Connection test failed. Check the values and try again."
                    }
                }
                .disabled(!isValid)
            }

            if let testMessage {
                Section {
                    Text(testMessage)
                        .foregroundStyle(.secondary)
                }
            }
        }
        .navigationBarBackButtonHidden(true)
    }
}
