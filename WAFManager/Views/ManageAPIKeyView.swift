import SwiftUI

struct ManageAPIKeyView: View {
    @Bindable var manager: APIConnectionManager
    @Environment(\.dismiss) private var dismiss

    let connectionID: UUID
    var tester: ConnectionTesting
    var onReplaceAPIKey: (UUID) -> Void
    var onSelectDestination: (AppDestination) -> Void
    var onWAFManagerTap: () -> Void
    var onAPIKeysTap: () -> Void

    @State private var name = ""
    @State private var apiID = ""
    @State private var testMessage: String?
    @State private var showDeleteAlert = false

    private var connection: APIConnection? {
        manager.connection(withID: connectionID)
    }

    private var isActive: Bool {
        manager.activeConnectionID == connectionID
    }

    var body: some View {
        Form {
            NavigationBanner(
                breadcrumbs: [
                    NavigationBreadcrumb(title: "API Keys", destination: .apiKeys),
                    NavigationBreadcrumb(title: "Manage API Key", destination: nil)
                ],
                onSelectDestination: onSelectDestination,
                onWAFManagerTap: onWAFManagerTap,
                onAPIKeysTap: onAPIKeysTap
            )
            .listRowInsets(EdgeInsets())

            if connection == nil {
                Section {
                    Text("Connection not found.")
                }
            } else {
                Section("Connection") {
                    TextField("Name", text: $name)
                    TextField("API ID", text: $apiID)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()

                    LabeledContent("Credential", value: "Stored Securely")

                    if isActive {
                        LabeledContent("Status", value: "Active")
                    }
                }

                Section("Actions") {
                    Button("Replace API Key") {
                        onReplaceAPIKey(connectionID)
                    }

                    Button("Test Connection") {
                        guard let connection else { return }
                        Task {
                            let isSuccess = await tester.testConnection(apiID: apiID, apiKey: connection.storedAPIKey)
                            testMessage = isSuccess ? "Connection test succeeded." : "Connection test failed. Check the values and try again."
                        }
                    }

                    if !isActive {
                        Button("Make Active") {
                            manager.setActiveConnection(connectionID)
                        }
                    }

                    Button("Save") {
                        manager.updateConnection(id: connectionID, name: name, apiID: apiID)
                        dismiss()
                    }

                    Button("Delete API Key", role: .destructive) {
                        showDeleteAlert = true
                    }
                }

                if let testMessage {
                    Section {
                        Text(testMessage)
                            .foregroundStyle(.secondary)
                    }
                }
            }
        }
        .onAppear {
            guard let connection else { return }
            name = connection.name
            apiID = connection.apiID
        }
        .alert("Delete API Key", isPresented: $showDeleteAlert) {
            Button("Delete", role: .destructive) {
                manager.deleteConnection(id: connectionID)
                dismiss()
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Are you sure you want to delete this API key connection?")
        }
        .navigationBarBackButtonHidden(true)
    }
}
