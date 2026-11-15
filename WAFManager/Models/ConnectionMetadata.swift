import Foundation

struct ConnectionMetadata: Codable, Hashable, Identifiable {
    let id: UUID
    var name: String
}

struct APICredentials: Codable, Equatable {
    var apiID: String
    var apiKey: String
}

extension APICredentials: CustomDebugStringConvertible {
    var debugDescription: String {
        "APICredentials(apiID: \(apiID), apiKey: <redacted>)"
    }
}
