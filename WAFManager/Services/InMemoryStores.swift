import Foundation

final class InMemoryCredentialStore: CredentialStoring {
    enum Behavior {
        case normal
        case failAll
    }

    var behavior: Behavior = .normal
    private var storage: [UUID: APICredentials] = [:]

    func createCredentials(_ credentials: APICredentials, for connectionID: UUID) throws {
        try ensureAvailable()
        if storage[connectionID] != nil {
            throw CredentialStoreError.duplicateCredential
        }
        storage[connectionID] = credentials
    }

    func credentials(for connectionID: UUID) throws -> APICredentials {
        try ensureAvailable()
        guard let credentials = storage[connectionID] else {
            throw CredentialStoreError.credentialNotFound
        }
        return credentials
    }

    func updateCredentials(_ credentials: APICredentials, for connectionID: UUID) throws {
        try ensureAvailable()
        guard storage[connectionID] != nil else {
            throw CredentialStoreError.credentialNotFound
        }
        storage[connectionID] = credentials
    }

    func deleteCredentials(for connectionID: UUID) throws {
        try ensureAvailable()
        storage.removeValue(forKey: connectionID)
    }

    func credentialsExist(for connectionID: UUID) throws -> Bool {
        try ensureAvailable()
        return storage[connectionID] != nil
    }

    func apiIDForDisplay(for connectionID: UUID) throws -> String {
        try credentials(for: connectionID).apiID
    }

    private func ensureAvailable() throws {
        if behavior == .failAll {
            throw CredentialStoreError.temporarilyUnavailable
        }
    }
}

final class InMemoryConnectionMetadataStore: ConnectionMetadataStoring {
    enum Behavior {
        case normal
        case decodeFailure
    }

    var behavior: Behavior = .normal
    private(set) var metadata: [ConnectionMetadata] = []
    private(set) var activeConnectionID: UUID?

    func saveConnectionMetadata(_ metadata: [ConnectionMetadata]) throws {
        self.metadata = metadata
    }

    func loadConnectionMetadata() throws -> [ConnectionMetadata] {
        if behavior == .decodeFailure {
            throw ConnectionMetadataStoreError.decodingFailed
        }
        return metadata
    }

    func saveActiveConnectionID(_ id: UUID?) {
        activeConnectionID = id
    }

    func loadActiveConnectionID() -> UUID? {
        activeConnectionID
    }

    func clearActiveConnectionID() {
        activeConnectionID = nil
    }
}
