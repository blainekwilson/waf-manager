import Foundation

struct APIConnection: Identifiable, Hashable {
    let id: UUID
    var name: String
    var apiID: String
    var storedAPIKey: String
    var mockAccounts: [ParentAccount]

    init(
        id: UUID = UUID(),
        name: String,
        apiID: String,
        storedAPIKey: String,
        mockAccounts: [ParentAccount]
    ) {
        self.id = id
        self.name = name
        self.apiID = apiID
        self.storedAPIKey = storedAPIKey
        self.mockAccounts = mockAccounts
    }
}
