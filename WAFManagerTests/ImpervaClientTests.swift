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
            if path == "/api/prov/v1/accounts" {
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
}
