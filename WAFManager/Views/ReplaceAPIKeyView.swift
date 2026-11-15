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
                        .accessibilityIdentifier("replace.apiKey")
                }

                Section("Actions") {
                    Button("Test Connection") {
                        testMessage = "Live connection testing will be available in 0.1.0-alpha.3."
                    }
                    .disabled(!isValid)
                    .accessibilityIdentifier("replace.test")

                    Button("Save") {
                        do {
                            try manager.replaceAPIKey(id: connectionID, newAPIKey: newAPIKey)
                            newAPIKey = ""
                            dismiss()
                        } catch {
                            errorMessage = error.localizedDescription
                        }
                    }
                    .disabled(!isValid)
                    .accessibilityIdentifier("replace.save")

                    Button("Cancel") {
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
        .onDisappear {
            newAPIKey = ""
        }
    }
}
