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

                        HStack {
                            Button("Accounts") {
                                manager.setActiveConnection(connection.id)
                                onAccounts(connection.id)
                            }

                            Button("Manage") {
                                onManage(connection.id)
                            }

                            if manager.activeConnectionID != connection.id {
                                Button("Make Active") {
                                    manager.setActiveConnection(connection.id)
                                }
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
        }
        .navigationBarBackButtonHidden(true)
    }
}
