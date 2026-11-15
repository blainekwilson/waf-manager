import Foundation

struct Subaccount: Identifiable, Hashable {
    let id: UUID
    var name: String
    var accountID: String

    init(id: UUID = UUID(), name: String, accountID: String) {
        self.id = id
        self.name = name
        self.accountID = accountID
    }
}

struct ParentAccount: Identifiable, Hashable {
    let id: UUID
    var name: String
    var accountID: String
    var subaccounts: [Subaccount]

    init(id: UUID = UUID(), name: String, accountID: String, subaccounts: [Subaccount]) {
        self.id = id
        self.name = name
        self.accountID = accountID
        self.subaccounts = subaccounts
    }
}
