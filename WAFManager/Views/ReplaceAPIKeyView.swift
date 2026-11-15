import SwiftUI

struct ReplaceAPIKeyView: View {
    @Bindable var manager: APIConnectionManager
    @Environment(\.dismiss) private var dismiss

    let connectionID: UUID
    var tester: ConnectionTesting
    var onSelectDestination: (AppDestination) -> Void
    var onWAFManagerTap: () -> Void
    var onAPIKeysTap: () -> Void

    @State private var newAPIKey = ""
    @State private var testMessage: String?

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
                    SecureField("Replacement API Key", text: $newAPIKey)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                }

                Section("Actions") {
                    Button("Test Connection") {
                        Task {
                            let isSuccess = await tester.testConnection(apiID: connection.apiID, apiKey: newAPIKey)
                            testMessage = isSuccess ? "Connection test succeeded." : "Connection test failed. Check the values and try again."
                        }
                    }
                    .disabled(!isValid)

                    Button("Save") {
                        manager.replaceAPIKey(id: connectionID, newAPIKey: newAPIKey)
                        dismiss()
                    }
                    .disabled(!isValid)

                    Button("Cancel") {
                        dismiss()
                    }
                }

                if let testMessage {
                    Section {
                        Text(testMessage)
                            .foregroundStyle(.secondary)
                    }
                }
            } else {
                Section {
                    Text("Connection not found.")
                }
            }
        }
        .navigationBarBackButtonHidden(true)
    }
}
