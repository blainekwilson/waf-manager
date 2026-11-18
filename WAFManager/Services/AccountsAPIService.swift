import Foundation

protocol AccountsAPIServicing {
    func validate(apiID: String, apiKey: String) async -> Result<Void, ImpervaError>
    func fetchAccountHierarchy(apiID: String, apiKey: String) async -> Result<(accounts: [ParentAccount], partialMessage: String?), ImpervaError>
}

struct AccountsAPIService: AccountsAPIServicing {
    private let client: ImpervaClient

    init(client: ImpervaClient) {
        self.client = client
    }

    func validate(apiID: String, apiKey: String) async -> Result<Void, ImpervaError> {
        await client.validateCredentials(apiID: apiID, apiKey: apiKey)
    }

    func fetchAccountHierarchy(apiID: String, apiKey: String) async -> Result<(accounts: [ParentAccount], partialMessage: String?), ImpervaError> {
        let result = await client.discoverAccounts(apiID: apiID, apiKey: apiKey)
        switch result {
        case .success(let discovery):
            return .success((buildHierarchy(discovery.accounts), discovery.partialFailureMessage))
        case .failure(let error):
            return .failure(error)
        }
    }

    private func buildHierarchy(_ discovered: [ImpervaDiscoveredAccount]) -> [ParentAccount] {
        var byID: [String: ImpervaDiscoveredAccount] = [:]
        for account in discovered {
            byID[account.accountID] = account
        }

        var groupedChildren: [String: [ImpervaDiscoveredAccount]] = [:]
        for account in discovered {
            if let parentID = account.parentAccountID, parentID != account.accountID {
                groupedChildren[parentID, default: []].append(account)
            }
        }

        // Root nodes are either true roots or orphaned nodes with unknown parents.
        let roots = discovered.filter { account in
            guard let parentID = account.parentAccountID else { return true }
            return byID[parentID] == nil || parentID == account.accountID
        }

        return roots
            .sorted(by: { $0.accountID < $1.accountID })
            .map { root in
                let subaccounts = (groupedChildren[root.accountID] ?? [])
                    .sorted(by: { $0.accountID < $1.accountID })
                    .map { child in
                        Subaccount(
                            name: child.name ?? "Account ID: \(child.accountID)",
                            accountID: child.accountID
                        )
                    }

                return ParentAccount(
                    name: root.name ?? "Account ID: \(root.accountID)",
                    accountID: root.accountID,
                    subaccounts: subaccounts
                )
            }
    }
}
