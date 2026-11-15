import Foundation

enum CredentialAvailability: String, Hashable, Codable {
    case available
    case missing
    case temporarilyUnavailable
}

struct APIConnection: Identifiable, Hashable {
    let id: UUID
    var name: String
    var apiID: String
    var credentialAvailability: CredentialAvailability
    var mockAccounts: [ParentAccount]

    init(
        id: UUID = UUID(),
        name: String,
        apiID: String,
        credentialAvailability: CredentialAvailability = .available,
        mockAccounts: [ParentAccount]
    ) {
        self.id = id
        self.name = name
        self.apiID = apiID
        self.credentialAvailability = credentialAvailability
        self.mockAccounts = mockAccounts
    }
}
