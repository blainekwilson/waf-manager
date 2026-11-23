import Foundation
import Observation

enum ConnectionManagerError: Error, LocalizedError {
    case missingRequiredInput
    case connectionNotFound
    case credentialsUnavailable
    case credentialStoreFailure
    case metadataStoreFailure
    case operationInProgress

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
        case .operationInProgress:
            return "A data center update is in progress. Try again when it has finished."
        }
    }
}

@MainActor
@Observable
final class APIConnectionManager {
    private let metadataStore: ConnectionMetadataStoring
    private let credentialStore: CredentialStoring
    private let accountsService: AccountsAPIServicing
    private let sitesService: SitesAPIServicing
    private let dataCentersService: DataCentersAPIServicing

    private(set) var connections: [APIConnection] = []
    private(set) var activeConnectionID: UUID?
    private(set) var accountSessionToken = UUID()
    private(set) var startupErrorMessage: String?
    private(set) var activeConnectionAccounts: [ParentAccount] = []
    private(set) var isLoadingAccounts = false
    private(set) var accountLoadErrorMessage: String?
    private(set) var accountLoadInfoMessage: String?
    private(set) var hasLoadedAccounts = false
    private(set) var siteSessionToken = UUID()
    private(set) var sitesAccountID: String?
    private(set) var activeSites: [Site] = []
    private(set) var isLoadingSites = false
    private(set) var siteLoadProgress = 0
    private(set) var siteLoadErrorMessage: String?
    private(set) var siteLoadInfoMessage: String?
    private(set) var hasLoadedSites = false
    private(set) var dataCenterSiteID: String?
    private(set) var dataCenterConfigurations: [ImpervaDataCentersConfiguration] = []
    private(set) var isLoadingDataCenters = false
    private(set) var dataCenterLoadErrorMessage: String?
    private(set) var hasLoadedDataCenters = false
    private(set) var isUpdatingDataCenters = false
    private(set) var dataCenterUpdateErrorMessage: String?

    private var accountLoadTask: Task<Void, Never>?
    private var accountOperationID: UUID?
    private var siteLoadTask: Task<Void, Never>?
    private var siteOperationID: UUID?
    private var dataCenterLoadTask: Task<Void, Never>?
    private var dataCenterOperationID: UUID?
    private var dataCenterEditSessions: [UUID: DataCenterEditSession] = [:]
    private var credentialGeneration: [UUID: Int] = [:]
    private var lastLoadedConnectionID: UUID?

    init(
        metadataStore: ConnectionMetadataStoring,
        credentialStore: CredentialStoring,
        accountsService: AccountsAPIServicing,
        sitesService: SitesAPIServicing,
        dataCentersService: DataCentersAPIServicing
    ) {
        self.metadataStore = metadataStore
        self.credentialStore = credentialStore
        self.accountsService = accountsService
        self.sitesService = sitesService
        self.dataCentersService = dataCentersService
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
        guard !isUpdatingDataCenters else { throw ConnectionManagerError.operationInProgress }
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
        guard !isUpdatingDataCenters else { throw ConnectionManagerError.operationInProgress }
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
        guard !isUpdatingDataCenters else { throw ConnectionManagerError.operationInProgress }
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
        guard !isUpdatingDataCenters else { return false }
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
        guard !isUpdatingDataCenters else { throw ConnectionManagerError.operationInProgress }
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

    func loadSitesIfNeeded(accountID: String) {
        guard hasUsableActiveConnection else {
            clearSiteData()
            return
        }
        guard !accountID.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            clearSiteData()
            return
        }
        if hasLoadedSites && sitesAccountID == accountID { return }
        startSiteLoad(accountID: accountID, forceRefresh: false)
    }

    func refreshSites(accountID: String) {
        guard hasUsableActiveConnection else {
            clearSiteData()
            return
        }
        startSiteLoad(accountID: accountID, forceRefresh: true)
    }

    func endSitesView(accountID: String) {
        guard sitesAccountID == accountID else { return }
        clearSiteData()
    }

    func loadDataCentersIfNeeded(siteID: String) {
        guard !isUpdatingDataCenters else { return }
        guard hasUsableActiveConnection,
              !siteID.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            clearDataCenterData()
            return
        }
        if hasLoadedDataCenters && dataCenterSiteID == siteID { return }
        startDataCenterLoad(siteID: siteID, forceRefresh: false)
    }

    func refreshDataCenters(siteID: String) async {
        guard !isUpdatingDataCenters else { return }
        guard hasUsableActiveConnection else {
            clearDataCenterData()
            return
        }
        startDataCenterLoad(siteID: siteID, forceRefresh: true)
        await dataCenterLoadTask?.value
    }

    func endDataCenterView(siteID: String) {
        guard !isUpdatingDataCenters else { return }
        guard !dataCenterEditSessions.values.contains(where: { $0.siteID == siteID }) else { return }
        guard dataCenterSiteID == siteID else { return }
        clearDataCenterData()
    }

    func beginDataCenterEditSession(for site: Site, accountID: String, accountName: String) -> Result<DataCenterEditSession, DataCenterEditError> {
        guard !isUpdatingDataCenters else { return .failure(.updateInProgress) }
        guard let activeConnectionID,
              let connection = activeConnection,
              connection.credentialAvailability == .available else {
            return .failure(.credentialsUnavailable)
        }
        guard let ownerAccountID = site.ownerAccountID,
              !ownerAccountID.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            return .failure(.unsupportedConfiguration("The site's owning account ID is unavailable; editing is disabled."))
        }
        guard hasLoadedDataCenters,
              dataCenterSiteID == site.siteID,
              !dataCenterConfigurations.isEmpty else {
            return .failure(.unsupportedConfiguration("Refresh the data center configuration before editing."))
        }
        if let reason = DataCenterEditEligibility.unsupportedReason(for: dataCenterConfigurations) {
            return .failure(.unsupportedConfiguration(reason))
        }

        let ownerName = activeConnectionAccounts
            .flatMap { parent in
                [(parent.accountID, parent.name)] + parent.subaccounts.map { ($0.accountID, $0.name) }
            }
            .first(where: { $0.0 == ownerAccountID })?.1 ?? "Account \(ownerAccountID)"
        let session = DataCenterEditSession(
            connectionID: activeConnectionID,
            credentialGeneration: credentialGeneration[activeConnectionID] ?? 0,
            connectionName: connection.name,
            accountID: accountID,
            accountName: accountName,
            ownerAccountID: ownerAccountID,
            ownerAccountName: ownerName,
            siteID: site.siteID,
            siteName: site.domainName,
            originalConfiguration: dataCenterConfigurations
        )
        dataCenterEditSessions[session.id] = session
        return .success(session)
    }

    func editSession(id: UUID) -> DataCenterEditSession? {
        guard let session = dataCenterEditSessions[id], isEditSessionCurrent(session) else { return nil }
        return session
    }

    func isEditSessionCurrent(_ session: DataCenterEditSession) -> Bool {
        activeConnectionID == session.connectionID
            && (credentialGeneration[session.connectionID] ?? 0) == session.credentialGeneration
            && dataCenterSiteID == session.siteID
            && dataCenterConfigurations == session.originalConfiguration
            && dataCenterEditSessions[session.id] == session
    }

    func cancelDataCenterEditSession(id: UUID) {
        guard !isUpdatingDataCenters else { return }
        dataCenterEditSessions.removeValue(forKey: id)
    }

    func updateDataCenters(
        sessionID: UUID,
        draft: DataCenterEditDraft
    ) async -> Result<[ImpervaDataCentersConfiguration], DataCenterEditError> {
        guard !isUpdatingDataCenters else { return .failure(.updateInProgress) }
        guard let session = dataCenterEditSessions[sessionID], isEditSessionCurrent(session) else {
            return .failure(.sessionExpired)
        }
        if let validationError = draft.validationError(for: session.originalConfiguration) {
            return .failure(.invalidProposal(validationError))
        }

        let request: ImpervaDataCentersUpdateRequest
        do {
            request = try draft.updateRequest(preserving: session.originalConfiguration)
        } catch let error as DataCenterEditError {
            return .failure(error)
        } catch {
            return .failure(.invalidProposal("The proposed configuration cannot be represented safely."))
        }

        guard let activeConnection = connection(withID: session.connectionID),
              activeConnection.credentialAvailability == .available else {
            return .failure(.credentialsUnavailable)
        }
        let credentials: APICredentials
        do {
            credentials = try credentialStore.credentials(for: session.connectionID)
        } catch {
            return .failure(.credentialsUnavailable)
        }

        isUpdatingDataCenters = true
        dataCenterUpdateErrorMessage = nil
        defer { isUpdatingDataCenters = false }

        // Never overwrite a configuration that changed after this edit session began.
        let preflight = await dataCentersService.fetchConfiguration(
            siteID: session.siteID,
            apiID: credentials.apiID,
            apiKey: credentials.apiKey
        )
        guard isEditSessionIdentityCurrent(session) else { return .failure(.connectionChanged) }
        switch preflight {
        case .failure(let error):
            return .failure(.updateFailed(error.localizedDescription))
        case .success(let current) where current != session.originalConfiguration:
            dataCenterConfigurations = current
            hasLoadedDataCenters = true
            dataCenterEditSessions.removeValue(forKey: sessionID)
            return .failure(.concurrentConfigurationChange)
        case .success:
            break
        }

        let putResult = await dataCentersService.updateConfiguration(
            siteID: session.siteID,
            request: request,
            apiID: credentials.apiID,
            apiKey: credentials.apiKey
        )
        guard isEditSessionIdentityCurrent(session) else {
            return .failure(.connectionChanged)
        }

        switch putResult {
        case .rejected(let error):
            dataCenterUpdateErrorMessage = error.localizedDescription
            return .failure(.updateFailed(error.localizedDescription))
        case .updated:
            break
        case .outcomeUnknown:
            let current = await dataCentersService.fetchConfiguration(
                siteID: session.siteID,
                apiID: credentials.apiID,
                apiKey: credentials.apiKey
            )
            guard isEditSessionIdentityCurrent(session) else {
                return .failure(.connectionChanged)
            }
            switch current {
            case .success(let configurations) where DataCenterUpdateVerifier.matches(proposed: request, actual: configurations):
                dataCenterConfigurations = configurations
                hasLoadedDataCenters = true
                dataCenterLoadErrorMessage = nil
                dataCenterEditSessions.removeValue(forKey: sessionID)
                return .success(configurations)
            case .success(let configurations):
                dataCenterConfigurations = configurations
                hasLoadedDataCenters = true
                dataCenterEditSessions.removeValue(forKey: sessionID)
                return .failure(configurations == session.originalConfiguration
                    ? .updateFailed("The update was not observed on readback. Review the current configuration before submitting again.")
                    : .updateOutcomeUnverified)
            case .failure:
                dataCenterEditSessions.removeValue(forKey: sessionID)
                return .failure(.updateOutcomeUnverified)
            }
        }

        let verification = await dataCentersService.fetchConfiguration(
            siteID: session.siteID,
            apiID: credentials.apiID,
            apiKey: credentials.apiKey
        )
        guard isEditSessionIdentityCurrent(session) else { return .failure(.connectionChanged) }
        switch verification {
        case .success(let configurations) where DataCenterUpdateVerifier.matches(proposed: request, actual: configurations):
            dataCenterConfigurations = configurations
            hasLoadedDataCenters = true
            dataCenterLoadErrorMessage = nil
            dataCenterEditSessions.removeValue(forKey: sessionID)
            return .success(configurations)
        case .success(let configurations):
            dataCenterConfigurations = configurations
            hasLoadedDataCenters = true
            dataCenterEditSessions.removeValue(forKey: sessionID)
            return .failure(.updateOutcomeUnverified)
        case .failure:
            dataCenterEditSessions.removeValue(forKey: sessionID)
            return .failure(.updateOutcomeUnverified)
        }
    }

    private func isEditSessionIdentityCurrent(_ session: DataCenterEditSession) -> Bool {
        activeConnectionID == session.connectionID
            && (credentialGeneration[session.connectionID] ?? 0) == session.credentialGeneration
            && dataCenterSiteID == session.siteID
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

    private func startSiteLoad(accountID: String, forceRefresh: Bool) {
        guard let activeConnectionID,
              let activeConnection = connection(withID: activeConnectionID),
              activeConnection.credentialAvailability == .available else {
            clearSiteData()
            return
        }

        if isLoadingSites && sitesAccountID == accountID && !forceRefresh { return }

        siteLoadTask?.cancel()
        let generation = credentialGeneration[activeConnectionID] ?? 0
        let operationID = UUID()
        siteOperationID = operationID
        sitesAccountID = accountID
        activeSites = []
        siteLoadProgress = 0
        siteLoadErrorMessage = nil
        siteLoadInfoMessage = nil
        hasLoadedSites = false
        isLoadingSites = true

        siteLoadTask = Task { [weak self] in
            guard let self else { return }
            do {
                let credentials = try self.credentialStore.credentials(for: activeConnectionID)
                try Task.checkCancellation()
                let result = await self.sitesService.fetchSites(
                    accountID: accountID,
                    apiID: credentials.apiID,
                    apiKey: credentials.apiKey,
                    onProgress: { [weak self] sites in
                        guard let self,
                              self.shouldApplySiteLoad(
                                connectionID: activeConnectionID,
                                accountID: accountID,
                                generation: generation,
                                operationID: operationID
                              ) else { return }
                        self.activeSites = sites
                        self.siteLoadProgress = sites.count
                    }
                )
                try Task.checkCancellation()
                guard self.shouldApplySiteLoad(
                    connectionID: activeConnectionID,
                    accountID: accountID,
                    generation: generation,
                    operationID: operationID
                ) else { return }

                switch result {
                case .success(let discovery):
                    self.activeSites = Site.sortedAlphabetically(discovery.sites)
                    self.siteLoadProgress = discovery.sites.count
                    self.siteLoadInfoMessage = discovery.partialFailureMessage
                    self.hasLoadedSites = true
                case .failure(let error):
                    self.siteLoadErrorMessage = error.localizedDescription
                    self.activeSites = []
                }
                self.isLoadingSites = false
            } catch CredentialStoreError.credentialNotFound {
                guard self.shouldApplySiteLoad(connectionID: activeConnectionID, accountID: accountID, generation: generation, operationID: operationID) else { return }
                self.isLoadingSites = false
                self.siteLoadErrorMessage = ImpervaError.missingCredentials.localizedDescription
            } catch CredentialStoreError.temporarilyUnavailable {
                guard self.shouldApplySiteLoad(connectionID: activeConnectionID, accountID: accountID, generation: generation, operationID: operationID) else { return }
                self.isLoadingSites = false
                self.siteLoadErrorMessage = ImpervaError.keychainUnavailable.localizedDescription
            } catch {
                guard self.shouldApplySiteLoad(connectionID: activeConnectionID, accountID: accountID, generation: generation, operationID: operationID) else { return }
                self.isLoadingSites = false
                self.siteLoadErrorMessage = ImpervaError.cancelled.localizedDescription
            }
        }
    }

    private func shouldApplySiteLoad(
        connectionID: UUID,
        accountID: String,
        generation: Int,
        operationID: UUID
    ) -> Bool {
        activeConnectionID == connectionID
            && sitesAccountID == accountID
            && credentialGeneration[connectionID] == generation
            && siteOperationID == operationID
    }

    private func startDataCenterLoad(siteID: String, forceRefresh: Bool) {
        guard let activeConnectionID,
              let activeConnection = connection(withID: activeConnectionID),
              activeConnection.credentialAvailability == .available else {
            clearDataCenterData()
            return
        }

        if isLoadingDataCenters && dataCenterSiteID == siteID && !forceRefresh { return }
        dataCenterLoadTask?.cancel()

        if dataCenterSiteID != siteID {
            dataCenterConfigurations = []
            hasLoadedDataCenters = false
        }
        let generation = credentialGeneration[activeConnectionID] ?? 0
        let operationID = UUID()
        dataCenterOperationID = operationID
        dataCenterSiteID = siteID
        dataCenterLoadErrorMessage = nil
        isLoadingDataCenters = true

        dataCenterLoadTask = Task { [weak self] in
            guard let self else { return }
            do {
                let credentials = try self.credentialStore.credentials(for: activeConnectionID)
                try Task.checkCancellation()
                let result = await self.dataCentersService.fetchConfiguration(
                    siteID: siteID,
                    apiID: credentials.apiID,
                    apiKey: credentials.apiKey
                )
                try Task.checkCancellation()
                guard self.shouldApplyDataCenterLoad(
                    connectionID: activeConnectionID,
                    generation: generation,
                    siteID: siteID,
                    operationID: operationID
                ) else { return }

                switch result {
                case .success(let configurations):
                    self.dataCenterConfigurations = configurations
                    self.hasLoadedDataCenters = true
                    self.dataCenterLoadErrorMessage = nil
                case .failure(let error):
                    self.dataCenterLoadErrorMessage = error.localizedDescription
                    if !self.hasLoadedDataCenters {
                        self.dataCenterConfigurations = []
                    }
                }
                self.isLoadingDataCenters = false
            } catch CredentialStoreError.credentialNotFound {
                guard self.shouldApplyDataCenterLoad(connectionID: activeConnectionID, generation: generation, siteID: siteID, operationID: operationID) else { return }
                self.isLoadingDataCenters = false
                self.dataCenterLoadErrorMessage = ImpervaError.missingCredentials.localizedDescription
                self.dataCenterConfigurations = []
                self.hasLoadedDataCenters = false
            } catch CredentialStoreError.temporarilyUnavailable {
                guard self.shouldApplyDataCenterLoad(connectionID: activeConnectionID, generation: generation, siteID: siteID, operationID: operationID) else { return }
                self.isLoadingDataCenters = false
                self.dataCenterLoadErrorMessage = ImpervaError.keychainUnavailable.localizedDescription
                self.dataCenterConfigurations = []
                self.hasLoadedDataCenters = false
            } catch {
                guard self.shouldApplyDataCenterLoad(connectionID: activeConnectionID, generation: generation, siteID: siteID, operationID: operationID) else { return }
                self.isLoadingDataCenters = false
                self.dataCenterLoadErrorMessage = ImpervaError.cancelled.localizedDescription
            }
        }
    }

    private func shouldApplyDataCenterLoad(
        connectionID: UUID,
        generation: Int,
        siteID: String,
        operationID: UUID
    ) -> Bool {
        activeConnectionID == connectionID
            && credentialGeneration[connectionID] == generation
            && dataCenterSiteID == siteID
            && dataCenterOperationID == operationID
    }

    private func clearDataCenterData() {
        dataCenterLoadTask?.cancel()
        dataCenterLoadTask = nil
        dataCenterOperationID = nil
        dataCenterEditSessions = [:]
        dataCenterUpdateErrorMessage = nil
        dataCenterSiteID = nil
        dataCenterConfigurations = []
        isLoadingDataCenters = false
        dataCenterLoadErrorMessage = nil
        hasLoadedDataCenters = false
    }

    private func clearSiteData() {
        clearDataCenterData()
        siteLoadTask?.cancel()
        siteLoadTask = nil
        siteOperationID = nil
        sitesAccountID = nil
        activeSites = []
        isLoadingSites = false
        siteLoadProgress = 0
        siteLoadErrorMessage = nil
        siteLoadInfoMessage = nil
        hasLoadedSites = false
        siteSessionToken = UUID()
    }

    private func clearAccountData() {
        clearSiteData()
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
