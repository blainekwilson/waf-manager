import Foundation
import Security

protocol CredentialStoring {
    func createCredentials(_ credentials: APICredentials, for connectionID: UUID) throws
    func credentials(for connectionID: UUID) throws -> APICredentials
    func updateCredentials(_ credentials: APICredentials, for connectionID: UUID) throws
    func deleteCredentials(for connectionID: UUID) throws
    func credentialsExist(for connectionID: UUID) throws -> Bool
    func apiIDForDisplay(for connectionID: UUID) throws -> String
}

enum CredentialStoreError: Error, Equatable {
    case credentialNotFound
    case duplicateCredential
    case temporarilyUnavailable
    case unexpectedStatus(OSStatus)
}

struct KeychainCredentialStore: CredentialStoring {
    private let serviceIdentifier: String

    init(serviceIdentifier: String = "com.blainekwilson.WAFManager.credentials") {
        self.serviceIdentifier = serviceIdentifier
    }

    func createCredentials(_ credentials: APICredentials, for connectionID: UUID) throws {
        let data = try JSONEncoder().encode(credentials)
        let status = SecItemAdd(baseQuery(for: connectionID, data: data) as CFDictionary, nil)
        switch status {
        case errSecSuccess:
            return
        case errSecDuplicateItem:
            throw CredentialStoreError.duplicateCredential
        case errSecInteractionNotAllowed, errSecNotAvailable:
            throw CredentialStoreError.temporarilyUnavailable
        default:
            throw CredentialStoreError.unexpectedStatus(status)
        }
    }

    func credentials(for connectionID: UUID) throws -> APICredentials {
        var query = baseQuery(for: connectionID)
        query[kSecMatchLimit as String] = kSecMatchLimitOne
        query[kSecReturnData as String] = true

        var item: CFTypeRef?
        let status = SecItemCopyMatching(query as CFDictionary, &item)

        switch status {
        case errSecSuccess:
            guard let data = item as? Data else {
                throw CredentialStoreError.unexpectedStatus(errSecInternalError)
            }
            return try JSONDecoder().decode(APICredentials.self, from: data)
        case errSecItemNotFound:
            throw CredentialStoreError.credentialNotFound
        case errSecInteractionNotAllowed, errSecNotAvailable:
            throw CredentialStoreError.temporarilyUnavailable
        default:
            throw CredentialStoreError.unexpectedStatus(status)
        }
    }

    func updateCredentials(_ credentials: APICredentials, for connectionID: UUID) throws {
        let data = try JSONEncoder().encode(credentials)
        let query = baseQuery(for: connectionID)
        let attributesToUpdate: [String: Any] = [
            kSecValueData as String: data,
            kSecAttrAccessible as String: kSecAttrAccessibleWhenUnlockedThisDeviceOnly
        ]

        let status = SecItemUpdate(query as CFDictionary, attributesToUpdate as CFDictionary)
        switch status {
        case errSecSuccess:
            return
        case errSecItemNotFound:
            throw CredentialStoreError.credentialNotFound
        case errSecInteractionNotAllowed, errSecNotAvailable:
            throw CredentialStoreError.temporarilyUnavailable
        default:
            throw CredentialStoreError.unexpectedStatus(status)
        }
    }

    func deleteCredentials(for connectionID: UUID) throws {
        let status = SecItemDelete(baseQuery(for: connectionID) as CFDictionary)
        switch status {
        case errSecSuccess, errSecItemNotFound:
            return
        case errSecInteractionNotAllowed, errSecNotAvailable:
            throw CredentialStoreError.temporarilyUnavailable
        default:
            throw CredentialStoreError.unexpectedStatus(status)
        }
    }

    func credentialsExist(for connectionID: UUID) throws -> Bool {
        var query = baseQuery(for: connectionID)
        query[kSecMatchLimit as String] = kSecMatchLimitOne
        query[kSecReturnAttributes as String] = true

        let status = SecItemCopyMatching(query as CFDictionary, nil)
        switch status {
        case errSecSuccess:
            return true
        case errSecItemNotFound:
            return false
        case errSecInteractionNotAllowed, errSecNotAvailable:
            throw CredentialStoreError.temporarilyUnavailable
        default:
            throw CredentialStoreError.unexpectedStatus(status)
        }
    }

    func apiIDForDisplay(for connectionID: UUID) throws -> String {
        try credentials(for: connectionID).apiID
    }

    private func baseQuery(for connectionID: UUID, data: Data? = nil) -> [String: Any] {
        var query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: serviceIdentifier,
            kSecAttrAccount as String: connectionID.uuidString,
            kSecAttrSynchronizable as String: kCFBooleanFalse as Any,
            kSecAttrAccessible as String: kSecAttrAccessibleWhenUnlockedThisDeviceOnly
        ]

        if let data {
            query[kSecValueData as String] = data
        }

        return query
    }
}
