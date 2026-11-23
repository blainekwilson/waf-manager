import Foundation

protocol DataCentersAPIServicing {
    func fetchConfiguration(
        siteID: String,
        apiID: String,
        apiKey: String
    ) async -> Result<[ImpervaDataCentersConfiguration], ImpervaError>

    func updateConfiguration(siteID: String, request: ImpervaDataCentersUpdateRequest, apiID: String, apiKey: String) async -> ImpervaConfigurationUpdateResult
}

struct DataCentersAPIService: DataCentersAPIServicing {
    private let client: ImpervaClient

    init(client: ImpervaClient) {
        self.client = client
    }

    func fetchConfiguration(
        siteID: String,
        apiID: String,
        apiKey: String
    ) async -> Result<[ImpervaDataCentersConfiguration], ImpervaError> {
        await client.discoverDataCenters(siteID: siteID, apiID: apiID, apiKey: apiKey)
    }

    func updateConfiguration(siteID: String, request: ImpervaDataCentersUpdateRequest, apiID: String, apiKey: String) async -> ImpervaConfigurationUpdateResult {
        await client.updateDataCenters(siteID: siteID, request: request, apiID: apiID, apiKey: apiKey)
    }
}
