import Foundation
import Testing
@testable import WAFManager

private final class MockURLProtocol: URLProtocol {
    static var requestHandler: ((URLRequest) throws -> (HTTPURLResponse, Data))?

    override class func canInit(with request: URLRequest) -> Bool {
        true
    }

    override class func canonicalRequest(for request: URLRequest) -> URLRequest {
        request
    }

    override func startLoading() {
        guard let handler = MockURLProtocol.requestHandler else {
            client?.urlProtocol(self, didFailWithError: URLError(.badServerResponse))
            return
        }

        do {
            let (response, data) = try handler(request)
            client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
            client?.urlProtocol(self, didLoad: data)
            client?.urlProtocolDidFinishLoading(self)
        } catch {
            client?.urlProtocol(self, didFailWithError: error)
        }
    }

    override func stopLoading() {}
}

@MainActor
@Suite(.serialized)
struct ImpervaClientTests {
    private func makeClient() -> LiveImpervaClient {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [MockURLProtocol.self]
        let session = URLSession(configuration: configuration)
        return LiveImpervaClient(session: session)
    }

    @Test func validateCredentialsBuildsExpectedRequest() async {
        let client = makeClient()

        MockURLProtocol.requestHandler = { request in
            #expect(request.url?.scheme == "https")
            #expect(request.url?.host == "my.imperva.com")
            #expect(request.url?.path == "/api/prov/v1/account")
            #expect(request.httpMethod == "POST")
            #expect(request.value(forHTTPHeaderField: "x-API-Id") == "id-1")
            #expect(request.value(forHTTPHeaderField: "x-API-Key") == "key-1")

            let body = "{\"res\":0,\"res_message\":\"OK\",\"account\":{\"account_id\":1000,\"account_name\":\"Primary\"}}"
            let response = HTTPURLResponse(
                url: request.url!,
                statusCode: 200,
                httpVersion: nil,
                headerFields: nil
            )!
            return (response, Data(body.utf8))
        }

        let result = await client.validateCredentials(apiID: "id-1", apiKey: "key-1")
        switch result {
        case .success:
            #expect(true)
        case .failure(let error):
            Issue.record("Unexpected failure: \(error.localizedDescription)")
        }
    }

    @Test func applicationErrorIn200ResponseIsHandled() async {
        let client = makeClient()

        MockURLProtocol.requestHandler = { request in
            let body = "{\"res\":9415,\"res_message\":\"Operation not allowed\"}"
            let response = HTTPURLResponse(
                url: request.url!,
                statusCode: 200,
                httpVersion: nil,
                headerFields: nil
            )!
            return (response, Data(body.utf8))
        }

        let result = await client.validateCredentials(apiID: "id-1", apiKey: "key-1")
        switch result {
        case .success:
            Issue.record("Expected operationNotAllowed error")
        case .failure(let error):
            #expect(error == .operationNotAllowed)
        }
    }

    @Test func discoverAccountsPaginatesManagedAndSubaccounts() async {
        let client = makeClient()

        MockURLProtocol.requestHandler = { request in
            let path = request.url?.path ?? ""
            let query = URLComponents(url: request.url!, resolvingAgainstBaseURL: false)?.queryItems ?? []
            let pageNum = query.first(where: { $0.name == "page_num" })?.value ?? "0"

            let body: String
            if path == "/api/prov/v1/account" {
                body = "{\"res\":0,\"res_message\":\"OK\",\"account\":{\"account_id\":1000,\"account_name\":\"Root\"}}"
            } else if path == "/api/prov/v1/accounts/listSubAccounts" {
                if let accountID = query.first(where: { $0.name == "account_id" })?.value, accountID == "1000" {
                    body = pageNum == "0" ? "[{\"sub_account_id\":2000,\"sub_account_name\":\"Sub A\"}]" : "[]"
                } else {
                    body = "[]"
                }
            } else if path == "/api/prov/v1/accounts/list" {
                body = pageNum == "0"
                    ? "{\"res\":0,\"res_message\":\"OK\",\"accounts\":[{\"account_id\":3000,\"account_name\":\"Managed\"}]}"
                    : "{\"res\":0,\"res_message\":\"OK\",\"accounts\":[]}"
            } else {
                body = "{\"res\":0,\"res_message\":\"OK\"}"
            }

            let response = HTTPURLResponse(
                url: request.url!,
                statusCode: 200,
                httpVersion: nil,
                headerFields: nil
            )!
            return (response, Data(body.utf8))
        }

        let result = await client.discoverAccounts(apiID: "id-1", apiKey: "key-1")
        switch result {
        case .success(let discovery):
            #expect(discovery.accounts.contains(where: { $0.accountID == "1000" && $0.parentAccountID == nil }))
            #expect(discovery.accounts.contains(where: { $0.accountID == "2000" && $0.parentAccountID == "1000" }))
            #expect(discovery.accounts.contains(where: { $0.accountID == "3000" && $0.parentAccountID == "1000" }))
        case .failure:
            Issue.record("Expected discovery success")
        }
    }

    @Test func discoverSitesUsesDocumentedRequestAndDecodesPublishedResponseSchema() async {
        let client = makeClient()
        var progress: [[Site]] = []

        MockURLProtocol.requestHandler = { request in
            #expect(request.url?.path == "/api/prov/v1/sites/list")
            #expect(request.httpMethod == "POST")
            #expect(request.value(forHTTPHeaderField: "x-API-Id") == "id-1")
            #expect(request.value(forHTTPHeaderField: "x-API-Key") == "key-1")
            let query = URLComponents(url: request.url!, resolvingAgainstBaseURL: false)?.queryItems ?? []
            #expect(query.first(where: { $0.name == "account_id" })?.value == "1000")
            #expect(query.first(where: { $0.name == "page_size" })?.value == "100")
            #expect(query.first(where: { $0.name == "page_num" })?.value == "0")
            let body = """
            {"res":0,"res_message":"OK","ApiResultSiteStatus":[
              {"site_id":42,"domain":"zeta.example.test"},
              {"site_id":"41","domain":"Alpha.example.test"}
            ]}
            """
            return (HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!, Data(body.utf8))
        }

        let result = await client.discoverSites(accountID: "1000", apiID: "id-1", apiKey: "key-1") { progress.append($0) }
        switch result {
        case .success(let discovery):
            #expect(discovery.isPartial == false)
            #expect(discovery.sites.map(\.siteID) == ["41", "42"])
            #expect(discovery.sites.map(\.domainName) == ["Alpha.example.test", "zeta.example.test"])
            #expect(progress.last?.count == 2)
        case .failure(let error):
            Issue.record("Unexpected site discovery failure: \(error.localizedDescription)")
        }
    }

    @Test func discoverSitesPaginatesSequentiallyAndDeduplicatesBySiteID() async {
        let client = makeClient()
        var requestedPages: [String] = []
        var progressCounts: [Int] = []

        MockURLProtocol.requestHandler = { request in
            let query = URLComponents(url: request.url!, resolvingAgainstBaseURL: false)?.queryItems ?? []
            let pageNum = query.first(where: { $0.name == "page_num" })?.value ?? "0"
            requestedPages.append(pageNum)
            let siteRows: [[String: Any]]
            if pageNum == "0" {
                siteRows = (0..<100).map { ["site_id": $0 + 1, "domain": "site\($0 + 1).example.test"] }
            } else {
                siteRows = [
                    ["site_id": 100, "domain": "duplicate.example.test"],
                    ["site_id": 101, "domain": "site101.example.test"]
                ]
            }
            let data = try JSONSerialization.data(withJSONObject: ["res": 0, "sites": siteRows])
            return (HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!, data)
        }

        let result = await client.discoverSites(accountID: "1000", apiID: "id-1", apiKey: "key-1") {
            progressCounts.append($0.count)
        }
        switch result {
        case .success(let discovery):
            #expect(requestedPages == ["0", "1"])
            #expect(discovery.isPartial == false)
            #expect(discovery.sites.count == 101)
            #expect(Set(discovery.sites.map(\.siteID)).count == 101)
            #expect(progressCounts == [100, 101])
        case .failure(let error):
            Issue.record("Unexpected site discovery failure: \(error.localizedDescription)")
        }
    }

    @Test func repeatedSitePageReturnsClearlyMarkedPartialResults() async {
        let client = makeClient()
        var pageNum = 0

        MockURLProtocol.requestHandler = { request in
            let rows = (0..<100).map { ["site_id": $0 + 1, "domain": "site\($0 + 1).example.test"] }
            let data = try JSONSerialization.data(withJSONObject: ["res": 0, "sites": rows])
            pageNum += 1
            return (HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!, data)
        }

        let result = await client.discoverSites(accountID: "1000", apiID: "id-1", apiKey: "key-1") { _ in }
        switch result {
        case .success(let discovery):
            #expect(pageNum == 2)
            #expect(discovery.sites.count == 100)
            #expect(discovery.isPartial)
            #expect(discovery.partialFailureMessage != nil)
        case .failure(let error):
            Issue.record("Expected partial site discovery, received \(error.localizedDescription)")
        }
    }

    @Test func http429MapsToRateLimited() async {
        let client = makeClient()

        MockURLProtocol.requestHandler = { request in
            let response = HTTPURLResponse(
                url: request.url!,
                statusCode: 429,
                httpVersion: nil,
                headerFields: ["Retry-After": "3"]
            )!
            return (response, Data())
        }

        let result = await client.validateCredentials(apiID: "id-1", apiKey: "key-1")
        switch result {
        case .success:
            Issue.record("Expected rate limited error")
        case .failure(let error):
            #expect(error == .rateLimited(retryAfter: 3))
        }
    }

    @Test func discoverDataCentersUsesOfficialV3GetAndDecodesOriginServers() async {
        let client = makeClient()

        MockURLProtocol.requestHandler = { request in
            #expect(request.url?.scheme == "https")
            #expect(request.url?.host == "my.imperva.com")
            #expect(request.url?.path == "/api/prov/v3/sites/5001/data-centers-configuration")
            #expect(request.httpMethod == "GET")
            #expect(request.httpBody == nil)
            #expect(request.value(forHTTPHeaderField: "x-API-Id") == "id-1")
            #expect(request.value(forHTTPHeaderField: "x-API-Key") == "key-1")
            #expect(URLComponents(url: request.url!, resolvingAgainstBaseURL: false)?.queryItems?.isEmpty != false)

            let body = """
            {"data":[{"lbAlgorithm":"GEO_PREFERRED","dataCenterMode":"MULTIPLE_DC","dataCenters":[
              {"name":"Primary","id":7001,"servers":[
                {"address":"192.0.2.10","id":8101,"isEnabled":true,"serverMode":"ACTIVE","weight":60},
                {"address":"192.0.2.11","id":8102,"isEnabled":true,"serverMode":"ACTIVE","weight":40}
              ]},
              {"name":"Secondary","id":7002,"servers":[
                {"address":"198.51.100.20","id":8201,"isEnabled":true,"serverMode":"ACTIVE","weight":100}
              ]}
            ]}]}
            """
            return (HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!, Data(body.utf8))
        }

        let result = await client.discoverDataCenters(siteID: "5001", apiID: "id-1", apiKey: "key-1")
        switch result {
        case .success(let configurations):
            #expect(configurations.count == 1)
            #expect(configurations[0].lbAlgorithm == "GEO_PREFERRED")
            #expect(configurations[0].dataCenters?.count == 2)
            #expect(configurations[0].dataCenters?.first?.servers?.count == 2)
            #expect(configurations[0].dataCenters?.last?.servers?.first?.address == "198.51.100.20")
        case .failure(let error):
            Issue.record("Unexpected Data Center discovery failure: \(error.localizedDescription)")
        }
    }

    @Test func dataCenterV3NotFoundErrorIsMappedWithoutExposingResponseBody() async {
        let client = makeClient()

        MockURLProtocol.requestHandler = { request in
            let body = "{\"errors\":[{\"status\":\"404\",\"code\":\"ERROR_2002\",\"message\":\"Private tenant detail\"}]}"
            return (HTTPURLResponse(url: request.url!, statusCode: 404, httpVersion: nil, headerFields: nil)!, Data(body.utf8))
        }

        let result = await client.discoverDataCenters(siteID: "5001", apiID: "id-1", apiKey: "key-1")
        switch result {
        case .success:
            Issue.record("Expected the documented not-found error")
        case .failure(let error):
            #expect(error == .resourceNotFound)
        }
        #expect(ImpervaError.resourceNotFound.localizedDescription != "Private tenant detail")
    }

    @Test func dataCenterUpdateUsesDocumentedPUTWithoutCaid() async throws {
        let client = makeClient()
        let center = ImpervaDataCenterConfiguration(
            name: "Primary", id: 7001, ipMode: "MULTIPLE_IP", webServersPerServer: 1,
            lbAlgorithm: "RANDOM", weight: nil, isEnabled: true, isActive: true,
            isContent: false, isRestOfTheWorld: false, geoLocations: nil, originPop: nil,
            servers: [ImpervaOriginServerConfiguration(address: "192.0.2.10", id: 8101, isEnabled: true, serverMode: "ACTIVE")]
        )
        let configuration = ImpervaDataCentersConfiguration(
            lbAlgorithm: "BEST_CONNECTION_TIME", failOverRequiredMonitors: "MOST",
            dataCenterMode: "SINGLE_DC", minAvailableServersForDataCenterUp: 1,
            isPersistent: true, dataCenters: [center]
        )
        var draft = try DataCenterEditDraft(configuration: [configuration])
        draft.originServers[0].address = "origin.example.test"
        let requestBody = try draft.updateRequest(preserving: [configuration])

        MockURLProtocol.requestHandler = { request in
            #expect(request.url?.path == "/api/prov/v3/sites/5001/data-centers-configuration")
            #expect(request.httpMethod == "PUT")
            #expect(request.value(forHTTPHeaderField: "x-API-Id") == "id-1")
            #expect(request.value(forHTTPHeaderField: "x-API-Key") == "key-1")
            #expect(request.value(forHTTPHeaderField: "Content-Type") == "application/json")
            let queryItems = URLComponents(url: request.url!, resolvingAgainstBaseURL: false)?.queryItems ?? []
            #expect(!queryItems.contains(where: { $0.name.lowercased() == "caid" }))

            let payload = try #require(JSONSerialization.jsonObject(with: request.httpBody ?? Data()) as? [String: Any])
            let data = try #require(payload["data"] as? [[String: Any]])
            #expect(data.first?["dataCenterMode"] as? String == "SINGLE_DC")
            let centers = try #require(data.first?["dataCenters"] as? [[String: Any]])
            let servers = try #require(centers.first?["servers"] as? [[String: Any]])
            #expect(servers.first?["address"] as? String == "origin.example.test")
            #expect(servers.first?["id"] as? Int == 8101)

            let response = HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!
            return (response, Data("{\"data\":[]}".utf8))
        }

        let result = await client.updateDataCenters(siteID: "5001", request: requestBody, apiID: "id-1", apiKey: "key-1")
        if case .updated = result {
            #expect(true)
        } else {
            Issue.record("Expected the update response to decode successfully")
        }
    }

    @Test func dataCenterUpdateDoesNotRetryUncertainServerFailure() async {
        let client = makeClient()
        var requestCount = 0
        let requestBody = ImpervaDataCentersUpdateRequest(data: [])
        MockURLProtocol.requestHandler = { request in
            requestCount += 1
            let response = HTTPURLResponse(url: request.url!, statusCode: 500, httpVersion: nil, headerFields: nil)!
            return (response, Data("{\"errors\":[]}".utf8))
        }

        let result = await client.updateDataCenters(siteID: "5001", request: requestBody, apiID: "id-1", apiKey: "key-1")
        #expect(requestCount == 1)
        if case .outcomeUnknown = result {
            #expect(true)
        } else {
            Issue.record("Expected an uncertain update outcome for a server error")
        }
    }

    @Test func dataCenterUpdateMapsClientErrorAsDefiniteRejection() async {
        let client = makeClient()
        MockURLProtocol.requestHandler = { request in
            let response = HTTPURLResponse(url: request.url!, statusCode: 400, httpVersion: nil, headerFields: nil)!
            return (response, Data("{\"errors\":[]}".utf8))
        }

        let result = await client.updateDataCenters(
            siteID: "5001",
            request: ImpervaDataCentersUpdateRequest(data: []),
            apiID: "id-1",
            apiKey: "key-1"
        )
        #expect(result == .rejected(.invalidRequest))
    }
}
