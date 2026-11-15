import SwiftUI

struct APIKeysListView: View {
    @Bindable var manager: APIConnectionManager
    var onAccounts: (UUID) -> Void
    var onManage: (UUID) -> Void
    var onAdd: () -> Void
    var onSelectDestination: (AppDestination) -> Void
    var onWAFManagerTap: () -> Void
    var onAPIKeysTap: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            NavigationBanner(
                breadcrumbs: [],
                onSelectDestination: onSelectDestination,
                onWAFManagerTap: onWAFManagerTap,
                onAPIKeysTap: onAPIKeysTap
            )

            List {
                if let startupErrorMessage = manager.startupErrorMessage {
                    Text(startupErrorMessage)
                        .foregroundStyle(.red)
                }

                if manager.connections.isEmpty {
                    Text("No API connections configured yet.")
                        .foregroundStyle(.secondary)
                }

                ForEach(manager.connections) { connection in
                    VStack(alignment: .leading, spacing: 10) {
                        HStack {
                            Text(connection.name)
                                .font(.headline)
                            Spacer()
                            if manager.activeConnectionID == connection.id {
                                Label("Active", systemImage: "checkmark.circle.fill")
                                    .labelStyle(.titleAndIcon)
                                    .foregroundStyle(.green)
                                    .font(.subheadline)
                            }
                        }

                        Text("API ID: \(connection.apiID)")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)

                        if connection.credentialAvailability != .available {
                            Text(manager.credentialStatusText(for: connection.id))
                                .font(.footnote)
                                .foregroundStyle(.orange)
                        }

                        HStack {
                            Button("Accounts") {
                                if manager.setActiveConnection(connection.id) {
                                    onAccounts(connection.id)
                                }
                            }
                            .disabled(connection.credentialAvailability != .available)
                            .accessibilityIdentifier("connection.\(connection.id.uuidString).accounts")

                            Button("Manage") {
                                onManage(connection.id)
                            }
                            .accessibilityIdentifier("connection.\(connection.id.uuidString).manage")

                            if manager.activeConnectionID != connection.id {
                                Button("Make Active") {
                                    _ = manager.setActiveConnection(connection.id)
                                }
                                .disabled(connection.credentialAvailability != .available)
                                .accessibilityIdentifier("connection.\(connection.id.uuidString).makeActive")
                            }
                        }
                        .buttonStyle(.bordered)
                    }
                    .padding(.vertical, 4)
                }
            }
            .listStyle(.plain)

            Button("Add API Key", action: onAdd)
                .buttonStyle(.borderedProminent)
                .padding(.horizontal)
                .accessibilityIdentifier("apiKeys.add")
        }
        .navigationBarBackButtonHidden(true)
    }
}
