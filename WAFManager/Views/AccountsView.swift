import SwiftUI

struct AccountsView: View {
    @Bindable var manager: APIConnectionManager
    var onSelectDestination: (AppDestination) -> Void
    var onWAFManagerTap: () -> Void
    var onAPIKeysTap: () -> Void

    @State private var searchText = ""
    @State private var expandedParentIDs: Set<UUID> = []

    private var activeConnectionName: String {
        manager.activeConnection?.name ?? "No Active Connection"
    }

    private var filteredAccounts: [ParentAccount] {
        let accounts = manager.activeConnectionAccounts

        let trimmedSearch = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmedSearch.isEmpty {
            return accounts
        }

        let query = trimmedSearch.lowercased()
        return accounts.compactMap { parent in
            let parentMatch = parent.name.lowercased().contains(query) || parent.accountID.lowercased().contains(query)
            let matchingSubaccounts = parent.subaccounts.filter {
                $0.name.lowercased().contains(query) || $0.accountID.lowercased().contains(query)
            }

            if parentMatch {
                return parent
            }

            if !matchingSubaccounts.isEmpty {
                return ParentAccount(
                    id: parent.id,
                    name: parent.name,
                    accountID: parent.accountID,
                    subaccounts: matchingSubaccounts
                )
            }

            return nil
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            NavigationBanner(
                breadcrumbs: [
                    NavigationBreadcrumb(title: "WAF Manager", destination: .accounts),
                    NavigationBreadcrumb(title: activeConnectionName, destination: nil)
                ],
                onSelectDestination: onSelectDestination,
                onWAFManagerTap: onWAFManagerTap,
                onAPIKeysTap: onAPIKeysTap
            )

            if manager.activeConnection == nil {
                ContentUnavailableView("No Active Connection", systemImage: "key.horizontal")
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                TextField("Search accounts", text: $searchText)
                    .textFieldStyle(.roundedBorder)
                    .padding(.horizontal)

                List {
                    if manager.isLoadingAccounts {
                        HStack(spacing: 10) {
                            ProgressView()
                            Text("Loading accounts...")
                                .foregroundStyle(.secondary)
                        }
                        .accessibilityIdentifier("accounts.loading")
                    }

                    if let accountLoadInfoMessage = manager.accountLoadInfoMessage {
                        Text(accountLoadInfoMessage)
                            .foregroundStyle(.orange)
                    }

                    if let accountLoadErrorMessage = manager.accountLoadErrorMessage {
                        VStack(alignment: .leading, spacing: 8) {
                            Text(accountLoadErrorMessage)
                                .foregroundStyle(.red)
                            Button("Retry") {
                                manager.refreshAccounts()
                            }
                            .buttonStyle(.bordered)
                            .accessibilityIdentifier("accounts.retry")
                        }
                    }

                    if !manager.isLoadingAccounts && filteredAccounts.isEmpty && manager.accountLoadErrorMessage == nil {
                        Text("No accounts available for this connection.")
                            .foregroundStyle(.secondary)
                            .accessibilityIdentifier("accounts.empty")
                    }

                    ForEach(filteredAccounts) { parent in
                        DisclosureGroup(
                            isExpanded: Binding(
                                get: { expandedParentIDs.contains(parent.id) },
                                set: { isExpanded in
                                    if isExpanded {
                                        expandedParentIDs.insert(parent.id)
                                    } else {
                                        expandedParentIDs.remove(parent.id)
                                    }
                                }
                            )
                        ) {
                            ForEach(parent.subaccounts) { subaccount in
                                VStack(alignment: .leading, spacing: 4) {
                                    Text(subaccount.name)
                                    Text("Account ID: \(subaccount.accountID)")
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                                .padding(.vertical, 2)
                            }
                        } label: {
                            VStack(alignment: .leading, spacing: 4) {
                                Text(parent.name)
                                    .font(.headline)
                                Text("Account ID: \(parent.accountID)")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                }
                .listStyle(.plain)
                .refreshable {
                    manager.refreshAccounts()
                }
            }
        }
        .navigationBarBackButtonHidden(true)
        .task(id: manager.activeConnectionID) {
            manager.loadAccountsIfNeeded()
        }
        .onChange(of: manager.accountSessionToken) {
            // Reset account-specific UI state when active connection changes.
            searchText = ""
            expandedParentIDs = []
        }
    }
}
