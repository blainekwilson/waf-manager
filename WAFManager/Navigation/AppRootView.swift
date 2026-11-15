import SwiftUI

struct AppRootView: View {
    @Bindable var manager: APIConnectionManager
    private let tester: ConnectionTesting

    @State private var path: [AppDestination] = []

    init(manager: APIConnectionManager, tester: ConnectionTesting = MockConnectionTester()) {
        self.manager = manager
        self.tester = tester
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
                tester: tester,
                onSave: { name, apiID, apiKey in
                    _ = manager.addConnection(name: name, apiID: apiID, apiKey: apiKey)
                    path = []
                },
                onSelectDestination: navigate(to:),
                onWAFManagerTap: navigateWAFManager,
                onAPIKeysTap: navigateAPIKeys
            )
        case .manageAPIKey(let connectionID):
            ManageAPIKeyView(
                manager: manager,
                connectionID: connectionID,
                tester: tester,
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
                tester: tester,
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
