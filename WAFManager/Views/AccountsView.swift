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
                        VStack(spacing: 0) {
                            HStack {
                                Button {
                                    onSelectDestination(.sites(accountID: parent.accountID, accountName: parent.name))
                                } label: {
                                    accountLabel(name: parent.name, accountID: parent.accountID, isParent: true)
                                        .frame(maxWidth: .infinity, alignment: .leading)
                                        .contentShape(Rectangle())
                                }
                                .buttonStyle(.plain)
                                .accessibilityIdentifier("accounts.open.\(parent.accountID)")

                                if !parent.subaccounts.isEmpty {
                                    Button {
                                        if expandedParentIDs.contains(parent.id) {
                                            expandedParentIDs.remove(parent.id)
                                        } else {
                                            expandedParentIDs.insert(parent.id)
                                        }
                                    } label: {
                                        Image(systemName: expandedParentIDs.contains(parent.id) ? "chevron.down" : "chevron.right")
                                            .font(.body.weight(.semibold))
                                            .frame(width: 44, height: 44)
                                            .contentShape(Rectangle())
                                    }
                                    .buttonStyle(.plain)
                                    .accessibilityLabel(expandedParentIDs.contains(parent.id) ? "Collapse subaccounts" : "Expand subaccounts")
                                    .accessibilityIdentifier("accounts.expand.\(parent.accountID)")
                                }
                            }

                            if expandedParentIDs.contains(parent.id) {
                                ForEach(parent.subaccounts) { subaccount in
                                    Button {
                                        onSelectDestination(.sites(accountID: subaccount.accountID, accountName: subaccount.name))
                                    } label: {
                                        accountLabel(name: subaccount.name, accountID: subaccount.accountID, isParent: false)
                                            .frame(maxWidth: .infinity, alignment: .leading)
                                            .contentShape(Rectangle())
                                    }
                                    .buttonStyle(.plain)
                                    .padding(.leading, 24)
                                    .accessibilityIdentifier("accounts.open.\(subaccount.accountID)")
                                }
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

    private func accountLabel(name: String, accountID: String, isParent: Bool) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(name)
                .font(isParent ? .headline : .body)
            Text("Account ID: \(accountID)")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .padding(.vertical, 8)
    }
}
