import SwiftUI

struct AppRootView: View {
    @Bindable var manager: APIConnectionManager

    @State private var path: [AppDestination] = []

    init(manager: APIConnectionManager) {
        self.manager = manager
    }

    var body: some View {
        NavigationStack(path: $path) {
            APIKeysListView(
                manager: manager,
                onAccounts: { connectionID in
                    manager.setActiveConnection(connectionID)
                    path = [.accounts]
                },
                onManage: { connectionID in
                    path.append(.manageAPIKey(connectionID))
                },
                onAdd: {
                    path.append(.addAPIKey)
                },
                onSelectDestination: navigate(to:),
                onWAFManagerTap: navigateWAFManager,
                onAPIKeysTap: navigateAPIKeys
            )
            .navigationDestination(for: AppDestination.self) { destination in
                destinationView(destination)
            }
        }
        .onAppear {
            if path.isEmpty && manager.hasUsableActiveConnection {
                path = [.accounts]
            }
        }
    }

    @ViewBuilder
    private func destinationView(_ destination: AppDestination) -> some View {
        switch destination {
        case .apiKeys:
            APIKeysListView(
                manager: manager,
                onAccounts: { connectionID in
                    manager.setActiveConnection(connectionID)
                    path = [.accounts]
                },
                onManage: { connectionID in
                    path.append(.manageAPIKey(connectionID))
                },
                onAdd: {
                    path.append(.addAPIKey)
                },
                onSelectDestination: navigate(to:),
                onWAFManagerTap: navigateWAFManager,
                onAPIKeysTap: navigateAPIKeys
            )
        case .addAPIKey:
            AddAPIKeyView(
                onSave: { name, apiID, apiKey in
                    do {
                        _ = try manager.addConnection(name: name, apiID: apiID, apiKey: apiKey)
                        path = []
                    } catch {
                        // The add view presents the sanitized error state.
                    }
                },
                onTestConnection: { apiID, apiKey in
                    await manager.validateCredentials(apiID: apiID, apiKey: apiKey)
                },
                onSelectDestination: navigate(to:),
                onWAFManagerTap: navigateWAFManager,
                onAPIKeysTap: navigateAPIKeys
            )
        case .manageAPIKey(let connectionID):
            ManageAPIKeyView(
                manager: manager,
                connectionID: connectionID,
                onReplaceAPIKey: { id in
                    path.append(.replaceAPIKey(id))
                },
                onSelectDestination: navigate(to:),
                onWAFManagerTap: navigateWAFManager,
                onAPIKeysTap: navigateAPIKeys
            )
        case .replaceAPIKey(let connectionID):
            ReplaceAPIKeyView(
                manager: manager,
                connectionID: connectionID,
                onSelectDestination: navigate(to:),
                onWAFManagerTap: navigateWAFManager,
                onAPIKeysTap: navigateAPIKeys
            )
        case .accounts:
            AccountsView(
                manager: manager,
                onSelectDestination: navigate(to:),
                onWAFManagerTap: navigateWAFManager,
                onAPIKeysTap: navigateAPIKeys
            )
        }
    }

    private func navigate(to destination: AppDestination) {
        switch destination {
        case .apiKeys:
            navigateAPIKeys()
        case .accounts:
            navigateWAFManager()
        case .addAPIKey, .manageAPIKey, .replaceAPIKey:
            path.append(destination)
        }
    }

    private func navigateWAFManager() {
        if manager.activeConnectionID != nil {
            path = [.accounts]
        } else {
            path = []
        }
    }

    private func navigateAPIKeys() {
        path = []
    }
}
