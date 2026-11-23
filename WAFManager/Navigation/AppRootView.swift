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
        .onChange(of: manager.activeConnectionID) { oldConnectionID, newConnectionID in
            if newConnectionID == nil {
                path = []
            } else if oldConnectionID != nil, oldConnectionID != newConnectionID {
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
                    _ = try manager.addConnection(name: name, apiID: apiID, apiKey: apiKey)
                    path = []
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
        case .sites(let accountID, let accountName):
            SitesView(
                manager: manager,
                accountID: accountID,
                accountName: accountName,
                onLeaveSitesFlow: { endSitesFlowIfNeeded(accountID: accountID) },
                onSelectDestination: navigate(to:),
                onWAFManagerTap: navigateWAFManager,
                onAPIKeysTap: navigateAPIKeys
            )
        case .siteManagement(let accountID, let accountName, let site):
            SiteManagementView(
                site: site,
                connectionName: manager.activeConnection?.name ?? "No Active Connection",
                accountID: accountID,
                accountName: accountName,
                onSelectDestination: navigate(to:),
                onWAFManagerTap: navigateWAFManager,
                onAPIKeysTap: navigateAPIKeys
            )
        case .dataCenter(let accountID, let accountName, let site):
            DataCenterView(
                manager: manager,
                site: site,
                accountID: accountID,
                accountName: accountName,
                connectionName: manager.activeConnection?.name ?? "No Active Connection",
                onSelectDestination: navigate(to:),
                onWAFManagerTap: navigateWAFManager,
                onAPIKeysTap: navigateAPIKeys
            )
        case .editDataCenter(let accountID, let accountName, let site, let sessionID):
            if let session = manager.editSession(id: sessionID) {
                EditDataCenterView(
                    manager: manager,
                    session: session,
                    onSelectDestination: navigate(to:),
                    onWAFManagerTap: navigateWAFManager,
                    onAPIKeysTap: navigateAPIKeys
                )
            } else {
                DataCenterView(
                    manager: manager,
                    site: site,
                    accountID: accountID,
                    accountName: accountName,
                    connectionName: manager.activeConnection?.name ?? "No Active Connection",
                    onSelectDestination: navigate(to:),
                    onWAFManagerTap: navigateWAFManager,
                    onAPIKeysTap: navigateAPIKeys
                )
            }
        }
    }

    private func navigate(to destination: AppDestination) {
        switch destination {
        case .apiKeys:
            navigateAPIKeys()
        case .accounts:
            navigateWAFManager()
        case .sites:
            path = [.accounts, destination]
        case .siteManagement(let accountID, let accountName, _):
            path = [
                .accounts,
                .sites(accountID: accountID, accountName: accountName),
                destination
            ]
        case .dataCenter(let accountID, let accountName, let site):
            path = [
                .accounts,
                .sites(accountID: accountID, accountName: accountName),
                .siteManagement(accountID: accountID, accountName: accountName, site: site),
                destination
            ]
        case .editDataCenter(let accountID, let accountName, let site, _):
            path = [
                .accounts,
                .sites(accountID: accountID, accountName: accountName),
                .siteManagement(accountID: accountID, accountName: accountName, site: site),
                .dataCenter(accountID: accountID, accountName: accountName, site: site),
                destination
            ]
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

    private func endSitesFlowIfNeeded(accountID: String) {
        Task { @MainActor in
            await Task.yield()
            let remainsInAccountSiteFlow = path.contains { destination in
                switch destination {
                case .sites(let id, _), .siteManagement(let id, _, _), .dataCenter(let id, _, _):
                    return id == accountID
                default:
                    return false
                }
            }
            if !remainsInAccountSiteFlow {
                manager.endSitesView(accountID: accountID)
            }
        }
    }
}
