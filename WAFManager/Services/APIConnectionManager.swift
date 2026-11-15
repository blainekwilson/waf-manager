import Foundation
import Observation

@MainActor
@Observable
final class APIConnectionManager {
    private(set) var connections: [APIConnection]
    private(set) var activeConnectionID: UUID?
    private(set) var accountSessionToken = UUID()

    init(connections: [APIConnection] = [], activeConnectionID: UUID? = nil) {
        self.connections = connections

        if connections.count == 1 {
            self.activeConnectionID = connections[0].id
        } else if let activeConnectionID, connections.contains(where: { $0.id == activeConnectionID }) {
            self.activeConnectionID = activeConnectionID
        } else {
            self.activeConnectionID = nil
        }
    }

    var activeConnection: APIConnection? {
        guard let activeConnectionID else { return nil }
        return connections.first(where: { $0.id == activeConnectionID })
    }

    @discardableResult
    func addConnection(name: String, apiID: String, apiKey: String) -> APIConnection {
        let connection = APIConnection(
            name: name,
            apiID: apiID,
            storedAPIKey: apiKey,
            mockAccounts: MockAccountFactory.accounts(for: name, seedIndex: connections.count)
        )

        connections.append(connection)

        if connections.count == 1 {
            setActiveConnection(connection.id)
        }

        return connection
    }

    func updateConnection(id: UUID, name: String, apiID: String) {
        guard let index = indexForConnection(id) else { return }
        connections[index].name = name
        connections[index].apiID = apiID
    }

    func replaceAPIKey(id: UUID, newAPIKey: String) {
        guard let index = indexForConnection(id) else { return }
        connections[index].storedAPIKey = newAPIKey
    }

    func setActiveConnection(_ id: UUID) {
        guard connections.contains(where: { $0.id == id }) else { return }

        if activeConnectionID != id {
            activeConnectionID = id
            accountSessionToken = UUID()
        }
    }

    func deleteConnection(id: UUID) {
        guard let index = indexForConnection(id) else { return }

        let isDeletingActive = connections[index].id == activeConnectionID
        connections.remove(at: index)

        if !isDeletingActive {
            if connections.count == 1 {
                activeConnectionID = connections[0].id
            }
            return
        }

        switch connections.count {
        case 0:
            activeConnectionID = nil
        case 1:
            activeConnectionID = connections[0].id
        default:
            activeConnectionID = nil
        }

        accountSessionToken = UUID()
    }

    func connection(withID id: UUID) -> APIConnection? {
        connections.first(where: { $0.id == id })
    }

    private func indexForConnection(_ id: UUID) -> Int? {
        connections.firstIndex(where: { $0.id == id })
    }
}

enum MockAccountFactory {
    private static let templates: [[ParentAccount]] = [
        [
            ParentAccount(
                name: "North America",
                accountID: "PA-1001",
                subaccounts: [
                    Subaccount(name: "NA Production", accountID: "SA-1101"),
                    Subaccount(name: "NA Staging", accountID: "SA-1102")
                ]
            ),
            ParentAccount(
                name: "Europe",
                accountID: "PA-1002",
                subaccounts: [
                    Subaccount(name: "EU Production", accountID: "SA-1201"),
                    Subaccount(name: "EU QA", accountID: "SA-1202")
                ]
            )
        ],
        [
            ParentAccount(
                name: "Retail Group",
                accountID: "PA-2001",
                subaccounts: [
                    Subaccount(name: "Retail US", accountID: "SA-2101"),
                    Subaccount(name: "Retail EU", accountID: "SA-2102")
                ]
            ),
            ParentAccount(
                name: "Media Group",
                accountID: "PA-2002",
                subaccounts: [
                    Subaccount(name: "Media Primary", accountID: "SA-2201"),
                    Subaccount(name: "Media Sandbox", accountID: "SA-2202")
                ]
            )
        ],
        [
            ParentAccount(
                name: "Enterprise Core",
                accountID: "PA-3001",
                subaccounts: [
                    Subaccount(name: "Core Edge", accountID: "SA-3101"),
                    Subaccount(name: "Core Internal", accountID: "SA-3102")
                ]
            ),
            ParentAccount(
                name: "Acquisitions",
                accountID: "PA-3002",
                subaccounts: [
                    Subaccount(name: "Acq East", accountID: "SA-3201"),
                    Subaccount(name: "Acq West", accountID: "SA-3202")
                ]
            )
        ]
    ]

    static func accounts(for connectionName: String, seedIndex: Int) -> [ParentAccount] {
        let template = templates[seedIndex % templates.count]
        return template.map { parent in
            ParentAccount(
                name: "\(connectionName) - \(parent.name)",
                accountID: parent.accountID,
                subaccounts: parent.subaccounts
            )
        }
    }
}
