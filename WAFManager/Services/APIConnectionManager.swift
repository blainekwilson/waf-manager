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
    private let accountsService: AccountsAPIServicing

    private(set) var connections: [APIConnection] = []
    private(set) var activeConnectionID: UUID?
    private(set) var accountSessionToken = UUID()
    private(set) var startupErrorMessage: String?
    private(set) var activeConnectionAccounts: [ParentAccount] = []
    private(set) var isLoadingAccounts = false
    private(set) var accountLoadErrorMessage: String?
    private(set) var accountLoadInfoMessage: String?
    private(set) var hasLoadedAccounts = false

    private var accountLoadTask: Task<Void, Never>?
    private var accountOperationID: UUID?
    private var credentialGeneration: [UUID: Int] = [:]
    private var lastLoadedConnectionID: UUID?

    init(
        metadataStore: ConnectionMetadataStoring,
        credentialStore: CredentialStoring,
        accountsService: AccountsAPIServicing
    ) {
        self.metadataStore = metadataStore
        self.credentialStore = credentialStore
        self.accountsService = accountsService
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
            mockAccounts: []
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
        credentialGeneration[connection.id] = 0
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
                incrementCredentialGeneration(for: id)
                accountSessionToken = UUID()
                clearAccountData()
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
            incrementCredentialGeneration(for: id)
            accountSessionToken = UUID()
            clearAccountData()
            loadAccountsIfNeeded()
        }
    }

    @discardableResult
    func setActiveConnection(_ id: UUID) -> Bool {
        guard let connection = connection(withID: id) else { return false }
        guard connection.credentialAvailability == .available else { return false }

        if activeConnectionID != id {
            accountLoadTask?.cancel()
            activeConnectionID = id
            accountSessionToken = UUID()
            clearAccountData()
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
        credentialGeneration.removeValue(forKey: id)
        if previousActiveID == id {
            accountLoadTask?.cancel()
            accountSessionToken = UUID()
            clearAccountData()
        }
    }

    func validateCredentials(apiID: String, apiKey: String) async -> Result<Void, ImpervaError> {
        await accountsService.validate(apiID: apiID, apiKey: apiKey)
    }

    func validateStoredConnection(_ id: UUID) async -> Result<Void, ImpervaError> {
        do {
            let credentials = try credentialStore.credentials(for: id)
            return await accountsService.validate(apiID: credentials.apiID, apiKey: credentials.apiKey)
        } catch CredentialStoreError.credentialNotFound {
            return .failure(.missingCredentials)
        } catch CredentialStoreError.temporarilyUnavailable {
            return .failure(.keychainUnavailable)
        } catch {
            return .failure(.missingCredentials)
        }
    }

    func validateUpdatedAPIID(connectionID: UUID, apiID: String) async -> Result<Void, ImpervaError> {
        do {
            let credentials = try credentialStore.credentials(for: connectionID)
            return await accountsService.validate(apiID: apiID, apiKey: credentials.apiKey)
        } catch CredentialStoreError.credentialNotFound {
            return .failure(.missingCredentials)
        } catch CredentialStoreError.temporarilyUnavailable {
            return .failure(.keychainUnavailable)
        } catch {
            return .failure(.missingCredentials)
        }
    }

    func validateReplacementAPIKey(connectionID: UUID, apiKey: String) async -> Result<Void, ImpervaError> {
        do {
            let credentials = try credentialStore.credentials(for: connectionID)
            return await accountsService.validate(apiID: credentials.apiID, apiKey: apiKey)
        } catch CredentialStoreError.credentialNotFound {
            return .failure(.missingCredentials)
        } catch CredentialStoreError.temporarilyUnavailable {
            return .failure(.keychainUnavailable)
        } catch {
            return .failure(.missingCredentials)
        }
    }

    func loadAccountsIfNeeded() {
        guard hasUsableActiveConnection else {
            clearAccountData()
            return
        }

        if hasLoadedAccounts && lastLoadedConnectionID == activeConnectionID {
            return
        }

        startAccountLoad(forceRefresh: false)
    }

    func refreshAccounts() {
        guard hasUsableActiveConnection else {
            clearAccountData()
            return
        }
        startAccountLoad(forceRefresh: true)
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
                    mockAccounts: []
                )
            }
            for connection in connections {
                credentialGeneration[connection.id] = 0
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

    private func startAccountLoad(forceRefresh: Bool) {
        guard let activeConnectionID,
              let activeConnection = connection(withID: activeConnectionID),
              activeConnection.credentialAvailability == .available else {
            clearAccountData()
            return
        }

        if isLoadingAccounts && !forceRefresh {
            return
        }

        let generation = credentialGeneration[activeConnectionID] ?? 0
        let operationID = UUID()
        accountOperationID = operationID
        accountLoadTask?.cancel()
        isLoadingAccounts = true
        accountLoadErrorMessage = nil

        accountLoadTask = Task { [weak self] in
            guard let self else { return }

            do {
                let credentials = try self.credentialStore.credentials(for: activeConnectionID)
                try Task.checkCancellation()

                let result = await self.accountsService.fetchAccountHierarchy(apiID: credentials.apiID, apiKey: credentials.apiKey)
                try Task.checkCancellation()

                guard self.shouldApplyAccountLoad(
                    connectionID: activeConnectionID,
                    generation: generation,
                    operationID: operationID
                ) else {
                    return
                }

                switch result {
                case .success(let payload):
                    self.activeConnectionAccounts = payload.accounts
                    self.hasLoadedAccounts = true
                    self.lastLoadedConnectionID = activeConnectionID
                    self.accountLoadErrorMessage = nil
                    self.accountLoadInfoMessage = payload.partialMessage
                case .failure(let error):
                    self.accountLoadErrorMessage = error.localizedDescription
                    self.accountLoadInfoMessage = nil
                    if !self.hasLoadedAccounts || self.lastLoadedConnectionID != activeConnectionID {
                        self.activeConnectionAccounts = []
                    }
                }
                self.isLoadingAccounts = false
            } catch CredentialStoreError.credentialNotFound {
                guard self.shouldApplyAccountLoad(connectionID: activeConnectionID, generation: generation, operationID: operationID) else {
                    return
                }
                self.isLoadingAccounts = false
                self.accountLoadErrorMessage = ImpervaError.missingCredentials.localizedDescription
                self.activeConnectionAccounts = []
            } catch CredentialStoreError.temporarilyUnavailable {
                guard self.shouldApplyAccountLoad(connectionID: activeConnectionID, generation: generation, operationID: operationID) else {
                    return
                }
                self.isLoadingAccounts = false
                self.accountLoadErrorMessage = ImpervaError.keychainUnavailable.localizedDescription
                self.activeConnectionAccounts = []
            } catch {
                guard self.shouldApplyAccountLoad(connectionID: activeConnectionID, generation: generation, operationID: operationID) else {
                    return
                }
                self.isLoadingAccounts = false
                self.accountLoadErrorMessage = ImpervaError.cancelled.localizedDescription
            }
        }
    }

    private func shouldApplyAccountLoad(connectionID: UUID, generation: Int, operationID: UUID) -> Bool {
        guard activeConnectionID == connectionID else { return false }
        guard credentialGeneration[connectionID] == generation else { return false }
        guard accountOperationID == operationID else { return false }
        return true
    }

    private func clearAccountData() {
        activeConnectionAccounts = []
        accountLoadErrorMessage = nil
        accountLoadInfoMessage = nil
        isLoadingAccounts = false
        hasLoadedAccounts = false
        lastLoadedConnectionID = nil
    }

    private func incrementCredentialGeneration(for connectionID: UUID) {
        credentialGeneration[connectionID, default: 0] += 1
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

}
