import Foundation

protocol SitesAPIServicing {
    func fetchSites(
        accountID: String,
        apiID: String,
        apiKey: String,
        onProgress: @MainActor @Sendable ([Site]) -> Void
    ) async -> Result<ImpervaSitesDiscoveryResult, ImpervaError>
}

struct SitesAPIService: SitesAPIServicing {
    private let client: ImpervaClient

    init(client: ImpervaClient) {
        self.client = client
    }

    func fetchSites(
        accountID: String,
        apiID: String,
        apiKey: String,
        onProgress: @MainActor @Sendable ([Site]) -> Void
    ) async -> Result<ImpervaSitesDiscoveryResult, ImpervaError> {
        await client.discoverSites(
            accountID: accountID,
            apiID: apiID,
            apiKey: apiKey,
            onProgress: onProgress
        )
    }
}
