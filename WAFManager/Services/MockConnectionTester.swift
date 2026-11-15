import Foundation

protocol ConnectionTesting {
    func testConnection(apiID: String, apiKey: String) async -> Bool
}

struct MockConnectionTester: ConnectionTesting {
    func testConnection(apiID: String, apiKey: String) async -> Bool {
        let trimmedID = apiID.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedKey = apiKey.trimmingCharacters(in: .whitespacesAndNewlines)
        return !trimmedID.isEmpty && !trimmedKey.isEmpty
    }
}
