//
//  WAFManagerTests.swift
//  WAFManagerTests
//
//  Created by Blaine Wilson on 11/15/26.
//

import Foundation
import Testing
@testable import WAFManager

struct WAFManagerTests {

    @MainActor
    private func makeManager(
        metadataStore: InMemoryConnectionMetadataStore? = nil,
        credentialStore: InMemoryCredentialStore? = nil
    ) -> APIConnectionManager {
        APIConnectionManager(
            metadataStore: metadataStore ?? InMemoryConnectionMetadataStore(),
            credentialStore: credentialStore ?? InMemoryCredentialStore(),
            accountsService: AccountsAPIService(client: FixtureImpervaClient())
        )
    }

    @Test func createRetrieveUpdateDeleteCredentials() throws {
        let store = InMemoryCredentialStore()
        let connectionID = UUID()

        try store.createCredentials(APICredentials(apiID: "id-1", apiKey: "key-1"), for: connectionID)
        #expect(try store.credentialsExist(for: connectionID))

        let created = try store.credentials(for: connectionID)
        #expect(created.apiID == "id-1")
        #expect(created.apiKey == "key-1")

        try store.updateCredentials(APICredentials(apiID: "id-2", apiKey: "key-2"), for: connectionID)
        let updated = try store.credentials(for: connectionID)
        #expect(updated.apiID == "id-2")
        #expect(updated.apiKey == "key-2")

        try store.deleteCredentials(for: connectionID)
        #expect(try !store.credentialsExist(for: connectionID))
    }

    @Test func retrievingNonexistentCredentialThrowsNotFound() {
        let store = InMemoryCredentialStore()

        #expect(throws: CredentialStoreError.credentialNotFound) {
            _ = try store.credentials(for: UUID())
        }
    }

    @Test func duplicateCredentialCreationIsRejected() throws {
        let store = InMemoryCredentialStore()
        let connectionID = UUID()

        try store.createCredentials(APICredentials(apiID: "id-1", apiKey: "key-1"), for: connectionID)

        #expect(throws: CredentialStoreError.duplicateCredential) {
            try store.createCredentials(APICredentials(apiID: "id-2", apiKey: "key-2"), for: connectionID)
        }
    }

    @MainActor
    @Test func failedConnectionCreationLeavesNoPartialConnection() {
        let metadataStore = InMemoryConnectionMetadataStore()
        let credentialStore = InMemoryCredentialStore()
        credentialStore.behavior = .failAll
        let manager = makeManager(metadataStore: metadataStore, credentialStore: credentialStore)

        #expect(throws: ConnectionManagerError.credentialStoreFailure) {
            _ = try manager.addConnection(name: "Primary", apiID: "id-1", apiKey: "key-1")
        }

        #expect(manager.connections.isEmpty)
        #expect(metadataStore.metadata.isEmpty)
    }

    @MainActor
    @Test func connectionPersistenceAndRestoreAcrossRestart() throws {
        let metadataStore = InMemoryConnectionMetadataStore()
        let credentialStore = InMemoryCredentialStore()

        let manager = makeManager(metadataStore: metadataStore, credentialStore: credentialStore)
        let first = try manager.addConnection(name: "Primary", apiID: "id-1", apiKey: "key-1")
        _ = try manager.addConnection(name: "Secondary", apiID: "id-2", apiKey: "key-2")
        _ = manager.setActiveConnection(first.id)

        let restored = makeManager(metadataStore: metadataStore, credentialStore: credentialStore)
        #expect(restored.connections.count == 2)
        #expect(restored.activeConnectionID == first.id)
    }

    @MainActor
    @Test func renameKeepsUUIDStableAndUpdatesMetadata() throws {
        let metadataStore = InMemoryConnectionMetadataStore()
        let credentialStore = InMemoryCredentialStore()
        let manager = makeManager(metadataStore: metadataStore, credentialStore: credentialStore)

        let connection = try manager.addConnection(name: "Primary", apiID: "id-1", apiKey: "key-1")
        try manager.updateConnection(id: connection.id, name: "Renamed", apiID: "id-1")

        let renamed = manager.connection(withID: connection.id)
        #expect(renamed?.id == connection.id)
        #expect(renamed?.name == "Renamed")
        #expect(metadataStore.metadata.contains(where: { $0.id == connection.id && $0.name == "Renamed" }))
    }

    @MainActor
    @Test func apiIDUpdateWritesToCredentialStore() throws {
        let credentialStore = InMemoryCredentialStore()
        let manager = makeManager(credentialStore: credentialStore)

        let connection = try manager.addConnection(name: "Primary", apiID: "id-1", apiKey: "key-1")
        try manager.updateConnection(id: connection.id, name: "Primary", apiID: "id-2")

        let credentials = try credentialStore.credentials(for: connection.id)
        #expect(credentials.apiID == "id-2")
        #expect(credentials.apiKey == "key-1")
    }

    @MainActor
    @Test func replaceAPIKeyUpdatesCredentialsWithoutActivatingInactiveConnection() throws {
        let credentialStore = InMemoryCredentialStore()
        let manager = makeManager(credentialStore: credentialStore)

        let first = try manager.addConnection(name: "Primary", apiID: "id-1", apiKey: "key-1")
        let second = try manager.addConnection(name: "Secondary", apiID: "id-2", apiKey: "key-2")
        #expect(manager.activeConnectionID == first.id)

        try manager.replaceAPIKey(id: second.id, newAPIKey: "new-key")

        let updated = try credentialStore.credentials(for: second.id)
        #expect(updated.apiKey == "new-key")
        #expect(manager.activeConnectionID == first.id)
    }

    @MainActor
    @Test func missingCredentialsOnRestoreAreHandled() throws {
        let metadataStore = InMemoryConnectionMetadataStore()
        let credentialStore = InMemoryCredentialStore()
        let connectionID = UUID()

        try metadataStore.saveConnectionMetadata([
            ConnectionMetadata(id: connectionID, name: "Broken")
        ])
        metadataStore.saveActiveConnectionID(connectionID)

        let restored = makeManager(metadataStore: metadataStore, credentialStore: credentialStore)
        #expect(restored.connections.count == 1)
        #expect(restored.connections[0].credentialAvailability == .missing)
        #expect(restored.activeConnectionID == nil)
    }

    @MainActor
    @Test func invalidMetadataIsHandledPredictably() {
        let metadataStore = InMemoryConnectionMetadataStore()
        metadataStore.behavior = .decodeFailure
        let manager = makeManager(metadataStore: metadataStore)

        #expect(manager.connections.isEmpty)
        #expect(manager.startupErrorMessage != nil)
    }

    @MainActor
    @Test func firstConnectionBecomesActiveAutomatically() throws {
        let manager = makeManager()

        let connection = try manager.addConnection(name: "Primary", apiID: "id-1", apiKey: "key-1")

        #expect(manager.activeConnectionID == connection.id)
    }

    @MainActor
    @Test func addingAdditionalConnectionsPreservesActiveSelection() throws {
        let manager = makeManager()

        let first = try manager.addConnection(name: "Primary", apiID: "id-1", apiKey: "key-1")
        _ = try manager.addConnection(name: "Secondary", apiID: "id-2", apiKey: "key-2")

        #expect(manager.activeConnectionID == first.id)
    }

    @MainActor
    @Test func explicitActivationWorks() throws {
        let manager = makeManager()

        _ = try manager.addConnection(name: "Primary", apiID: "id-1", apiKey: "key-1")
        let second = try manager.addConnection(name: "Secondary", apiID: "id-2", apiKey: "key-2")

        #expect(manager.setActiveConnection(second.id))
        #expect(manager.activeConnectionID == second.id)
    }

    @MainActor
    @Test func activationFailsWhenCredentialsMissing() throws {
        let metadataStore = InMemoryConnectionMetadataStore()
        let credentialStore = InMemoryCredentialStore()
        let missingID = UUID()
        try metadataStore.saveConnectionMetadata([ConnectionMetadata(id: missingID, name: "Missing")])

        let manager = makeManager(metadataStore: metadataStore, credentialStore: credentialStore)

        #expect(!manager.setActiveConnection(missingID))
        #expect(manager.activeConnectionID == nil)
    }

    @MainActor
    @Test func deletingInactiveConnectionPreservesActiveSelection() throws {
        let manager = makeManager()

        let first = try manager.addConnection(name: "Primary", apiID: "id-1", apiKey: "key-1")
        let second = try manager.addConnection(name: "Secondary", apiID: "id-2", apiKey: "key-2")

        try manager.deleteConnection(id: second.id)

        #expect(manager.activeConnectionID == first.id)
    }

    @MainActor
    @Test func deletingActiveConnectionWithOneRemainingActivatesRemainingConnection() throws {
        let manager = makeManager()

        let first = try manager.addConnection(name: "Primary", apiID: "id-1", apiKey: "key-1")
        let second = try manager.addConnection(name: "Secondary", apiID: "id-2", apiKey: "key-2")

        try manager.deleteConnection(id: first.id)

        #expect(manager.activeConnectionID == second.id)
    }

    @MainActor
    @Test func deletingActiveConnectionWithMultipleRemainingClearsActiveSelection() throws {
        let manager = makeManager()

        let first = try manager.addConnection(name: "Primary", apiID: "id-1", apiKey: "key-1")
        _ = try manager.addConnection(name: "Secondary", apiID: "id-2", apiKey: "key-2")
        _ = try manager.addConnection(name: "Tertiary", apiID: "id-3", apiKey: "key-3")

        _ = manager.setActiveConnection(first.id)
        try manager.deleteConnection(id: first.id)

        #expect(manager.activeConnectionID == nil)
    }

    @MainActor
    @Test func deletingLastConnectionClearsActiveSelection() throws {
        let manager = makeManager()

        let connection = try manager.addConnection(name: "Only", apiID: "id-1", apiKey: "key-1")
        try manager.deleteConnection(id: connection.id)

        #expect(manager.activeConnectionID == nil)
    }

    @MainActor
    @Test func activeConnectionPersistsAcrossRestart() throws {
        let metadataStore = InMemoryConnectionMetadataStore()
        let credentialStore = InMemoryCredentialStore()
        let manager = makeManager(metadataStore: metadataStore, credentialStore: credentialStore)

        let first = try manager.addConnection(name: "Primary", apiID: "id-1", apiKey: "key-1")
        let second = try manager.addConnection(name: "Secondary", apiID: "id-2", apiKey: "key-2")
        _ = manager.setActiveConnection(second.id)

        let restored = makeManager(metadataStore: metadataStore, credentialStore: credentialStore)
        #expect(restored.activeConnectionID == second.id)
        #expect(restored.activeConnectionID != first.id)
    }

    @MainActor
    @Test func invalidActiveConnectionUUIDIsReconciled() throws {
        let metadataStore = InMemoryConnectionMetadataStore()
        let credentialStore = InMemoryCredentialStore()

        let validID = UUID()
        try metadataStore.saveConnectionMetadata([ConnectionMetadata(id: validID, name: "Only")])
        metadataStore.saveActiveConnectionID(UUID())
        try credentialStore.createCredentials(APICredentials(apiID: "id-1", apiKey: "key-1"), for: validID)

        let manager = makeManager(metadataStore: metadataStore, credentialStore: credentialStore)
        #expect(manager.activeConnectionID == validID)
    }

    @MainActor
    @Test func switchingConnectionsClearsPreviousAccountSessionData() throws {
        let manager = makeManager()

        _ = try manager.addConnection(name: "Primary", apiID: "id-1", apiKey: "key-1")
        let second = try manager.addConnection(name: "Secondary", apiID: "id-2", apiKey: "key-2")
        let tokenBeforeSwitch = manager.accountSessionToken

        _ = manager.setActiveConnection(second.id)
        #expect(manager.accountSessionToken != tokenBeforeSwitch)
    }

    @MainActor
    @Test func replacingActiveCredentialsInvalidatesAccountSessionData() throws {
        let manager = makeManager()

        let first = try manager.addConnection(name: "Primary", apiID: "id-1", apiKey: "key-1")
        let tokenBeforeReplace = manager.accountSessionToken

        try manager.replaceAPIKey(id: first.id, newAPIKey: "new-key")
        #expect(manager.accountSessionToken != tokenBeforeReplace)
    }

    @MainActor
    @Test func failedCredentialDeletionIsReportedAndStateIsPreserved() throws {
        let credentialStore = InMemoryCredentialStore()
        let manager = makeManager(credentialStore: credentialStore)

        let connection = try manager.addConnection(name: "Primary", apiID: "id-1", apiKey: "key-1")
        credentialStore.behavior = .failAll

        #expect(throws: Error.self) {
            try manager.deleteConnection(id: connection.id)
        }

        #expect(manager.connection(withID: connection.id) != nil)
    }

    @MainActor
    @Test func failedCredentialReplacementPreservesOriginalCredentials() throws {
        let credentialStore = InMemoryCredentialStore()
        let manager = makeManager(credentialStore: credentialStore)

        let connection = try manager.addConnection(name: "Primary", apiID: "id-1", apiKey: "key-1")
        credentialStore.behavior = .failAll

        #expect(throws: ConnectionManagerError.credentialsUnavailable) {
            try manager.replaceAPIKey(id: connection.id, newAPIKey: "new-key")
        }

        credentialStore.behavior = .normal
        let credentials = try credentialStore.credentials(for: connection.id)
        #expect(credentials.apiKey == "key-1")
    }

    @MainActor
    @Test func temporarilyUnavailableCredentialsAreNotTreatedAsDeleted() throws {
        let credentialStore = InMemoryCredentialStore()
        let manager = makeManager(credentialStore: credentialStore)

        let connection = try manager.addConnection(name: "Primary", apiID: "id-1", apiKey: "key-1")
        credentialStore.behavior = .failAll
        manager.refreshCredentialStatus(for: connection.id)
        #expect(manager.connection(withID: connection.id)?.credentialAvailability == .temporarilyUnavailable)

        credentialStore.behavior = .normal
        manager.refreshCredentialStatus(for: connection.id)
        #expect(manager.connection(withID: connection.id)?.credentialAvailability == .available)
    }

    @Test func credentialStorageDoesNotWriteSecretsToUserDefaults() throws {
        let suiteName = "com.blainekwilson.WAFManager.tests.userdefaults.\(UUID().uuidString)"
        guard let defaults = UserDefaults(suiteName: suiteName) else {
            Issue.record("Unable to create isolated UserDefaults suite")
            return
        }
        defaults.removePersistentDomain(forName: suiteName)

        let store = UserDefaultsConnectionMetadataStore(defaults: defaults, keyNamespace: suiteName)
        let metadata = [ConnectionMetadata(id: UUID(), name: "Primary")]
        try store.saveConnectionMetadata(metadata)
        store.saveActiveConnectionID(metadata[0].id)

        let serialized = defaults.data(forKey: "\(suiteName).connections")
        #expect(serialized != nil)
        if let serialized, let text = String(data: serialized, encoding: .utf8) {
            #expect(!text.contains("key-1"))
            #expect(!text.contains("apiKey"))
        }

        defaults.removePersistentDomain(forName: suiteName)
    }

}
