import Foundation
import Observation

enum ConnectionManagerError: Error, LocalizedError {
    case missingRequiredInput
    case connectionNotFound
    case credentialsUnavailable
    case credentialStoreFailure
    case metadataStoreFailure

    var errorDescription: String? {
        switch self {
        case .missingRequiredInput:
            return "Please enter all required values."
        case .connectionNotFound:
            return "The selected connection is no longer available."
        case .credentialsUnavailable:
            return "Credentials are missing or temporarily unavailable."
        case .credentialStoreFailure:
            return "Unable to securely store credentials right now."
        case .metadataStoreFailure:
            return "Unable to update saved connection information right now."
        }
    }
}

@MainActor
@Observable
final class APIConnectionManager {
    private let metadataStore: ConnectionMetadataStoring
    private let credentialStore: CredentialStoring

    private(set) var connections: [APIConnection] = []
    private(set) var activeConnectionID: UUID?
    private(set) var accountSessionToken = UUID()
    private(set) var startupErrorMessage: String?

    init(
        metadataStore: ConnectionMetadataStoring,
        credentialStore: CredentialStoring
    ) {
        self.metadataStore = metadataStore
        self.credentialStore = credentialStore
        restoreState()
    }

    var activeConnection: APIConnection? {
        guard let activeConnectionID else { return nil }
        return connections.first(where: { $0.id == activeConnectionID })
    }

    var hasUsableActiveConnection: Bool {
        guard let activeConnection else { return false }
        return activeConnection.credentialAvailability == .available
    }

    func credentialStatusText(for connectionID: UUID) -> String {
        guard let connection = connection(withID: connectionID) else {
            return "Unavailable"
        }

        switch connection.credentialAvailability {
        case .available:
            return "Stored Securely"
        case .missing:
            return "Credentials Missing"
        case .temporarilyUnavailable:
            return "Temporarily Unavailable"
        }
    }

    @discardableResult
    func addConnection(name: String, apiID: String, apiKey: String) throws -> APIConnection {
        let trimmedName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedAPIID = apiID.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmedName.isEmpty || trimmedAPIID.isEmpty || apiKey.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            throw ConnectionManagerError.missingRequiredInput
        }

        let connection = APIConnection(
            name: trimmedName,
            apiID: trimmedAPIID,
            mockAccounts: MockAccountFactory.accounts(for: trimmedName, seedIndex: connections.count)
        )

        do {
            try credentialStore.createCredentials(
                APICredentials(apiID: trimmedAPIID, apiKey: apiKey),
                for: connection.id
            )
        } catch {
            throw ConnectionManagerError.credentialStoreFailure
        }

        let previousConnections = connections
        let previousActiveID = activeConnectionID

        connections.append(connection)
        applyActiveConnectionRulesAfterMutation()

        do {
            try persistCurrentMetadata()
            persistActiveConnection()
        } catch {
            connections = previousConnections
            activeConnectionID = previousActiveID
            do {
                try credentialStore.deleteCredentials(for: connection.id)
            } catch {
                // Keep sanitized failure messaging for the UI.
            }
            throw error
        }

        return connection
    }

    func updateConnection(id: UUID, name: String, apiID: String) throws {
        guard let index = indexForConnection(id) else { return }
        let trimmedName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedAPIID = apiID.trimmingCharacters(in: .whitespacesAndNewlines)

        if trimmedName.isEmpty || trimmedAPIID.isEmpty {
            throw ConnectionManagerError.missingRequiredInput
        }

        let previousConnection = connections[index]
        connections[index].name = trimmedName
        connections[index].apiID = trimmedAPIID

        do {
            let existingCredentials = try credentialStore.credentials(for: id)
            let updated = APICredentials(apiID: trimmedAPIID, apiKey: existingCredentials.apiKey)
            try credentialStore.updateCredentials(updated, for: id)
            connections[index].credentialAvailability = .available
            if activeConnectionID == id {
                accountSessionToken = UUID()
            }
        } catch CredentialStoreError.credentialNotFound {
            connections[index].credentialAvailability = .missing
        } catch CredentialStoreError.temporarilyUnavailable {
            connections[index].credentialAvailability = .temporarilyUnavailable
            throw ConnectionManagerError.credentialsUnavailable
        } catch {
            connections[index] = previousConnection
            throw ConnectionManagerError.credentialStoreFailure
        }

        do {
            try persistCurrentMetadata()
        } catch {
            connections[index] = previousConnection
            throw error
        }
    }

    func replaceAPIKey(id: UUID, newAPIKey: String) throws {
        guard let index = indexForConnection(id) else { return }

        if newAPIKey.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            throw ConnectionManagerError.missingRequiredInput
        }

        let apiIDForConnection = connections[index].apiID
        if apiIDForConnection.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || apiIDForConnection == "Unavailable" {
            throw ConnectionManagerError.credentialsUnavailable
        }

        let updated = APICredentials(apiID: apiIDForConnection, apiKey: newAPIKey)

        do {
            try credentialStore.updateCredentials(updated, for: id)
        } catch CredentialStoreError.credentialNotFound {
            do {
                try credentialStore.createCredentials(updated, for: id)
            } catch {
                throw ConnectionManagerError.credentialStoreFailure
            }
        } catch CredentialStoreError.temporarilyUnavailable {
            throw ConnectionManagerError.credentialsUnavailable
        } catch {
            throw ConnectionManagerError.credentialStoreFailure
        }

        connections[index].credentialAvailability = .available
        if activeConnectionID == id {
            accountSessionToken = UUID()
        }
    }

    @discardableResult
    func setActiveConnection(_ id: UUID) -> Bool {
        guard let connection = connection(withID: id) else { return false }
        guard connection.credentialAvailability == .available else { return false }

        if activeConnectionID != id {
            activeConnectionID = id
            accountSessionToken = UUID()
            persistActiveConnection()
        }

        return true
    }

    func deleteConnection(id: UUID) throws {
        guard let index = indexForConnection(id) else { return }
        let previousConnections = connections
        let previousActiveID = activeConnectionID

        connections.remove(at: index)
        applyActiveConnectionRulesAfterMutation()

        do {
            try credentialStore.deleteCredentials(for: id)
            try persistCurrentMetadata()
            persistActiveConnection()
        } catch {
            connections = previousConnections
            activeConnectionID = previousActiveID
            throw error
        }
        if previousActiveID == id {
            accountSessionToken = UUID()
        }
    }

    func refreshCredentialStatus(for connectionID: UUID) {
        guard let index = indexForConnection(connectionID) else { return }

        do {
            let apiID = try credentialStore.apiIDForDisplay(for: connectionID)
            connections[index].apiID = apiID
            connections[index].credentialAvailability = .available
        } catch CredentialStoreError.credentialNotFound {
            connections[index].credentialAvailability = .missing
        } catch CredentialStoreError.temporarilyUnavailable {
            connections[index].credentialAvailability = .temporarilyUnavailable
        } catch {
            connections[index].credentialAvailability = .temporarilyUnavailable
        }
    }

    func connection(withID id: UUID) -> APIConnection? {
        connections.first(where: { $0.id == id })
    }

    private func indexForConnection(_ id: UUID) -> Int? {
        connections.firstIndex(where: { $0.id == id })
    }

    private func restoreState() {
        do {
            let metadata = try metadataStore.loadConnectionMetadata()
            connections = metadata.map { metadata in
                let credentialState: CredentialAvailability
                let displayAPIID: String

                do {
                    displayAPIID = try credentialStore.apiIDForDisplay(for: metadata.id)
                    credentialState = .available
                } catch CredentialStoreError.credentialNotFound {
                    displayAPIID = "Unavailable"
                    credentialState = .missing
                } catch CredentialStoreError.temporarilyUnavailable {
                    displayAPIID = "Unavailable"
                    credentialState = .temporarilyUnavailable
                } catch {
                    displayAPIID = "Unavailable"
                    credentialState = .temporarilyUnavailable
                }

                return APIConnection(
                    id: metadata.id,
                    name: metadata.name,
                    apiID: displayAPIID,
                    credentialAvailability: credentialState,
                    mockAccounts: MockAccountFactory.accounts(for: metadata.name, seedIndex: seedIndex(for: metadata.id))
                )
            }
        } catch {
            startupErrorMessage = ConnectionManagerError.metadataStoreFailure.localizedDescription
            connections = []
        }

        let storedActiveID = metadataStore.loadActiveConnectionID()
        activeConnectionID = reconciledActiveConnectionID(from: storedActiveID)
        persistActiveConnection()
    }

    private func reconciledActiveConnectionID(from storedActiveID: UUID?) -> UUID? {
        let usableConnections = connections.filter { $0.credentialAvailability == .available }

        if usableConnections.isEmpty {
            return nil
        }

        if usableConnections.count == 1 {
            return usableConnections[0].id
        }

        if let storedActiveID,
           usableConnections.contains(where: { $0.id == storedActiveID }) {
            return storedActiveID
        }

        return nil
    }

    private func applyActiveConnectionRulesAfterMutation() {
        if connections.isEmpty {
            activeConnectionID = nil
            return
        }

        let usableConnections = connections.filter { $0.credentialAvailability == .available }

        if usableConnections.count == 1 {
            activeConnectionID = usableConnections[0].id
            return
        }

        if let activeConnectionID,
           usableConnections.contains(where: { $0.id == activeConnectionID }) {
            self.activeConnectionID = activeConnectionID
            return
        }

        self.activeConnectionID = nil
    }

    private func persistCurrentMetadata() throws {
        let metadata = connections.map {
            ConnectionMetadata(id: $0.id, name: $0.name)
        }

        do {
            try metadataStore.saveConnectionMetadata(metadata)
        } catch {
            throw ConnectionManagerError.metadataStoreFailure
        }
    }

    private func persistActiveConnection() {
        if let activeConnectionID {
            metadataStore.saveActiveConnectionID(activeConnectionID)
        } else {
            metadataStore.clearActiveConnectionID()
        }
    }

    private func seedIndex(for id: UUID) -> Int {
        abs(id.hashValue)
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
