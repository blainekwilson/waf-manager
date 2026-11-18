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
    @State private var isTesting = false
    @State private var isSaving = false
    @State private var validatedAPIID: String?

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
                        guard !isTesting else { return }
                        isTesting = true
                        testMessage = "Testing connection..."
                        errorMessage = nil

                        Task {
                            let result = await manager.validateStoredConnection(connectionID)
                            await MainActor.run {
                                switch result {
                                case .success:
                                    validatedAPIID = apiID
                                    testMessage = "Connection successful."
                                case .failure(let error):
                                    validatedAPIID = nil
                                    testMessage = nil
                                    errorMessage = error.localizedDescription
                                }
                                isTesting = false
                            }
                        }
                    }
                    .disabled(isTesting || isSaving)
                    .accessibilityIdentifier("manage.test")

                    if !isActive {
                        Button("Make Active") {
                            _ = manager.setActiveConnection(connectionID)
                        }
                        .accessibilityIdentifier("manage.makeActive")
                    }

                    Button("Save") {
                        guard !isSaving else { return }
                        isSaving = true
                        errorMessage = nil

                        Task {
                            let needsValidation = apiID != connection?.apiID
                            if needsValidation {
                                let result = await manager.validateUpdatedAPIID(connectionID: connectionID, apiID: apiID)
                                if case .failure(let error) = result {
                                    await MainActor.run {
                                        isSaving = false
                                        validatedAPIID = nil
                                        errorMessage = error.localizedDescription
                                    }
                                    return
                                }
                                await MainActor.run {
                                    validatedAPIID = apiID
                                }
                            }

                            await MainActor.run {
                                do {
                                    try manager.updateConnection(id: connectionID, name: name, apiID: apiID)
                                    isSaving = false
                                    dismiss()
                                } catch {
                                    isSaving = false
                                    errorMessage = error.localizedDescription
                                }
                            }
                        }
                    }
                    .disabled(isSaving || isTesting)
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
            validatedAPIID = apiID
        }
        .onChange(of: apiID) {
            if apiID != connection?.apiID {
                validatedAPIID = nil
            }
            testMessage = nil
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
