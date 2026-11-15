import SwiftUI

struct ManageAPIKeyView: View {
    @Bindable var manager: APIConnectionManager
    @Environment(\.dismiss) private var dismiss

    let connectionID: UUID
    var onReplaceAPIKey: (UUID) -> Void
    var onSelectDestination: (AppDestination) -> Void
    var onWAFManagerTap: () -> Void
    var onAPIKeysTap: () -> Void

    @State private var name = ""
    @State private var apiID = ""
    @State private var testMessage: String?
    @State private var errorMessage: String?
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
                        .accessibilityIdentifier("manage.name")
                    TextField("API ID", text: $apiID)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .accessibilityIdentifier("manage.apiID")

                    LabeledContent("Credential", value: manager.credentialStatusText(for: connectionID))

                    if isActive {
                        LabeledContent("Status", value: "Active")
                    }
                }

                Section("Actions") {
                    Button("Replace API Key") {
                        onReplaceAPIKey(connectionID)
                    }
                    .accessibilityIdentifier("manage.replace")

                    Button("Test Connection") {
                        testMessage = "Live connection testing will be available in 0.1.0-alpha.3."
                    }
                    .accessibilityIdentifier("manage.test")

                    if !isActive {
                        Button("Make Active") {
                            _ = manager.setActiveConnection(connectionID)
                        }
                        .accessibilityIdentifier("manage.makeActive")
                    }

                    Button("Save") {
                        do {
                            try manager.updateConnection(id: connectionID, name: name, apiID: apiID)
                            dismiss()
                        } catch {
                            errorMessage = error.localizedDescription
                        }
                    }
                    .accessibilityIdentifier("manage.save")

                    Button("Delete API Key", role: .destructive) {
                        showDeleteAlert = true
                    }
                    .accessibilityIdentifier("manage.delete")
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
        }
        .onAppear {
            guard let connection else { return }
            name = connection.name
            apiID = connection.apiID
        }
        .alert("Delete API Key", isPresented: $showDeleteAlert) {
            Button("Delete", role: .destructive) {
                do {
                    try manager.deleteConnection(id: connectionID)
                    dismiss()
                } catch {
                    errorMessage = error.localizedDescription
                }
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Are you sure you want to delete this API key connection?")
        }
        .navigationBarBackButtonHidden(true)
    }
}
