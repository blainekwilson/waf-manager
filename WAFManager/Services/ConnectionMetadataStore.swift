import Foundation

protocol ConnectionMetadataStoring {
    func saveConnectionMetadata(_ metadata: [ConnectionMetadata]) throws
    func loadConnectionMetadata() throws -> [ConnectionMetadata]
    func saveActiveConnectionID(_ id: UUID?)
    func loadActiveConnectionID() -> UUID?
    func clearActiveConnectionID()
}

enum ConnectionMetadataStoreError: Error, Equatable {
    case decodingFailed
}

struct UserDefaultsConnectionMetadataStore: ConnectionMetadataStoring {
    private let defaults: UserDefaults
    private let connectionsKey: String
    private let activeConnectionKey: String

    init(
        defaults: UserDefaults = .standard,
        keyNamespace: String = "com.blainekwilson.WAFManager"
    ) {
        self.defaults = defaults
        self.connectionsKey = "\(keyNamespace).connections"
        self.activeConnectionKey = "\(keyNamespace).activeConnectionID"
    }

    func saveConnectionMetadata(_ metadata: [ConnectionMetadata]) throws {
        let data = try JSONEncoder().encode(metadata)
        defaults.set(data, forKey: connectionsKey)
    }

    func loadConnectionMetadata() throws -> [ConnectionMetadata] {
        guard let data = defaults.data(forKey: connectionsKey) else {
            return []
        }

        do {
            return try JSONDecoder().decode([ConnectionMetadata].self, from: data)
        } catch {
            throw ConnectionMetadataStoreError.decodingFailed
        }
    }

    func saveActiveConnectionID(_ id: UUID?) {
        defaults.set(id?.uuidString, forKey: activeConnectionKey)
    }

    func loadActiveConnectionID() -> UUID? {
        guard let uuidString = defaults.string(forKey: activeConnectionKey) else {
            return nil
        }
        return UUID(uuidString: uuidString)
    }

    func clearActiveConnectionID() {
        defaults.removeObject(forKey: activeConnectionKey)
    }
}
