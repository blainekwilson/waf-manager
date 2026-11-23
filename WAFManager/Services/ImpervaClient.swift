import Foundation
import OSLog

protocol ImpervaClient {
    func validateCredentials(apiID: String, apiKey: String) async -> Result<Void, ImpervaError>
    func discoverAccounts(apiID: String, apiKey: String) async -> Result<ImpervaDiscoveryResult, ImpervaError>
    func discoverSites(
        accountID: String,
        apiID: String,
        apiKey: String,
        onProgress: @MainActor @Sendable ([Site]) -> Void
    ) async -> Result<ImpervaSitesDiscoveryResult, ImpervaError>
    func discoverDataCenters(siteID: String, apiID: String, apiKey: String) async -> Result<[ImpervaDataCentersConfiguration], ImpervaError>
    func updateDataCenters(
        siteID: String,
        request: ImpervaDataCentersUpdateRequest,
        apiID: String,
        apiKey: String
    ) async -> ImpervaConfigurationUpdateResult
}

private final class ImpervaRedirectBlocker: NSObject, URLSessionTaskDelegate {
    func urlSession(
        _ session: URLSession,
        task: URLSessionTask,
        willPerformHTTPRedirection response: HTTPURLResponse,
        newRequest request: URLRequest,
        completionHandler: @escaping (URLRequest?) -> Void
    ) {
        completionHandler(nil)
    }
}

struct LiveImpervaClient: ImpervaClient {
    private let baseURL = URL(string: "https://my.imperva.com")
    private let session: URLSession
    private let logger = Logger(subsystem: "com.blainekwilson.WAFManager", category: "ImpervaAPI")

    init(session: URLSession? = nil) {
        if let session {
            self.session = session
            return
        }

        let redirectDelegate = ImpervaRedirectBlocker()
        let configuration = URLSessionConfiguration.ephemeral
        configuration.timeoutIntervalForRequest = 20
        configuration.timeoutIntervalForResource = 40
        configuration.requestCachePolicy = .reloadIgnoringLocalCacheData
        configuration.urlCache = nil
        configuration.httpCookieStorage = nil
        configuration.httpShouldSetCookies = false
        configuration.waitsForConnectivity = false
        self.session = URLSession(configuration: configuration, delegate: redirectDelegate, delegateQueue: nil)
    }

    func validateCredentials(apiID: String, apiKey: String) async -> Result<Void, ImpervaError> {
        let trimmedID = apiID.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedKey = apiKey.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedID.isEmpty, !trimmedKey.isEmpty else {
            return .failure(.missingCredentials)
        }

        do {
            _ = try await sendRequest(
                operation: .getAccountStatus,
                path: "/api/prov/v1/account",
                query: [:],
                apiID: trimmedID,
                apiKey: trimmedKey,
                decode: ImpervaAccountStatusResponse.self
            )
            return .success(())
        } catch let error as ImpervaError {
            return .failure(error)
        } catch {
            return .failure(.invalidResponse)
        }
    }

    func discoverAccounts(apiID: String, apiKey: String) async -> Result<ImpervaDiscoveryResult, ImpervaError> {
        let trimmedID = apiID.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedKey = apiKey.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedID.isEmpty, !trimmedKey.isEmpty else {
            return .failure(.missingCredentials)
        }

        do {
            let accountStatus = try await sendRequest(
                operation: .getAccountStatus,
                path: "/api/prov/v1/account",
                query: [:],
                apiID: trimmedID,
                apiKey: trimmedKey,
                decode: ImpervaAccountStatusResponse.self
            )

            guard let rootAccount = accountStatus.account else {
                return .failure(.invalidResponse)
            }

            var discovered = Set<ImpervaDiscoveredAccount>()
            discovered.insert(ImpervaDiscoveredAccount(
                accountID: rootAccount.accountID,
                name: rootAccount.name,
                parentAccountID: nil
            ))

            var partialFailures: [String] = []
            do {
                let subaccounts = try await paginatedSubaccounts(
                    parentAccountID: rootAccount.accountID,
                    apiID: trimmedID,
                    apiKey: trimmedKey
                )
                for subaccount in subaccounts {
                    discovered.insert(ImpervaDiscoveredAccount(
                        accountID: subaccount.subAccountID,
                        name: subaccount.subAccountName,
                        parentAccountID: rootAccount.accountID
                    ))
                }
            } catch let error as ImpervaError {
                if error.isOperationUnsupported {
                    // Some accounts do not support listSubAccounts; fall back to accounts/list scoped by root account.
                    do {
                        let fallbackAccounts = try await paginatedManagedAccounts(
                            accountID: rootAccount.accountID,
                            apiID: trimmedID,
                            apiKey: trimmedKey
                        )
                        for fallbackAccount in fallbackAccounts {
                            discovered.insert(ImpervaDiscoveredAccount(
                                accountID: fallbackAccount.accountID,
                                name: fallbackAccount.name,
                                parentAccountID: rootAccount.accountID
                            ))
                        }
                    } catch let fallbackError as ImpervaError {
                        if !fallbackError.isOperationUnsupported {
                            partialFailures.append("Could not list root subaccounts")
                        }
                    }
                } else {
                    partialFailures.append("Could not list root subaccounts")
                }
            }

            do {
                let managedAccounts = try await paginatedManagedAccounts(
                    accountID: nil,
                    apiID: trimmedID,
                    apiKey: trimmedKey
                )

                for managedAccount in managedAccounts {
                    discovered.insert(ImpervaDiscoveredAccount(
                        accountID: managedAccount.accountID,
                        name: managedAccount.name,
                        parentAccountID: rootAccount.accountID
                    ))

                    do {
                        let subaccounts = try await paginatedSubaccounts(
                            parentAccountID: managedAccount.accountID,
                            apiID: trimmedID,
                            apiKey: trimmedKey
                        )
                        for subaccount in subaccounts {
                            discovered.insert(ImpervaDiscoveredAccount(
                                accountID: subaccount.subAccountID,
                                name: subaccount.subAccountName,
                                parentAccountID: managedAccount.accountID
                            ))
                        }
                    } catch let error as ImpervaError {
                        if !error.isOperationUnsupported {
                            partialFailures.append("Could not list some managed subaccounts")
                        }
                    }
                }
            } catch let error as ImpervaError {
                if !error.isOperationUnsupported {
                    partialFailures.append("Could not list managed accounts")
                }
            }

            let result = ImpervaDiscoveryResult(
                accounts: discovered.sorted(by: { $0.accountID < $1.accountID }),
                isPartial: !partialFailures.isEmpty,
                partialFailureMessage: partialFailures.first
            )
            return .success(result)
        } catch let error as ImpervaError {
            return .failure(error)
        } catch {
            return .failure(.invalidResponse)
        }
    }

    func discoverSites(
        accountID: String,
        apiID: String,
        apiKey: String,
        onProgress: @MainActor @Sendable ([Site]) -> Void
    ) async -> Result<ImpervaSitesDiscoveryResult, ImpervaError> {
        let trimmedID = apiID.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedKey = apiKey.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedAccountID = accountID.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedID.isEmpty, !trimmedKey.isEmpty, !trimmedAccountID.isEmpty else {
            return .failure(.missingCredentials)
        }

        do {
            var pageNum = 0
            let pageSize = 100
            var sitesByID: [String: Site] = [:]
            var seenPageFingerprints = Set<String>()

            while true {
                try Task.checkCancellation()
                do {
                    let response = try await sendRequest(
                        operation: .listSites,
                        path: "/api/prov/v1/sites/list",
                        query: [
                            "account_id": trimmedAccountID,
                            "page_size": String(pageSize),
                            "page_num": String(pageNum)
                        ],
                        apiID: trimmedID,
                        apiKey: trimmedKey,
                        decode: ImpervaSitesResponse.self
                    )

                    let fingerprint = response.sites.map(\.siteID).sorted().joined(separator: ",")
                    guard seenPageFingerprints.insert(fingerprint).inserted else {
                        guard !sitesByID.isEmpty else { return .failure(.paginationFailed) }
                        return .success(ImpervaSitesDiscoveryResult(
                            sites: Site.sortedAlphabetically(Array(sitesByID.values)),
                            isPartial: true,
                            partialFailureMessage: "Site pagination repeated a page; showing retrieved sites only."
                        ))
                    }

                    for payload in response.sites {
                        sitesByID[payload.siteID] = payload.site
                    }
                    onProgress(Site.sortedAlphabetically(Array(sitesByID.values)))

                    if response.sites.count < pageSize {
                        return .success(ImpervaSitesDiscoveryResult(
                            sites: Site.sortedAlphabetically(Array(sitesByID.values)),
                            isPartial: false,
                            partialFailureMessage: nil
                        ))
                    }
                    pageNum += 1
                } catch is CancellationError {
                    throw CancellationError()
                } catch let error as ImpervaError {
                    if error == .cancelled {
                        throw error
                    }
                    guard !sitesByID.isEmpty else { throw error }
                    return .success(ImpervaSitesDiscoveryResult(
                        sites: Site.sortedAlphabetically(Array(sitesByID.values)),
                        isPartial: true,
                        partialFailureMessage: "Site pagination stopped before all sites were retrieved."
                    ))
                }
            }
        } catch is CancellationError {
            return .failure(.cancelled)
        } catch let error as ImpervaError {
            return .failure(error)
        } catch {
            return .failure(.invalidResponse)
        }
    }

    func discoverDataCenters(
        siteID: String,
        apiID: String,
        apiKey: String
    ) async -> Result<[ImpervaDataCentersConfiguration], ImpervaError> {
        let trimmedID = apiID.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedKey = apiKey.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedSiteID = siteID.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedID.isEmpty, !trimmedKey.isEmpty else {
            return .failure(.missingCredentials)
        }
        guard let numericSiteID = Int64(trimmedSiteID), numericSiteID >= 0 else {
            return .failure(.invalidRequest)
        }

        do {
            let response = try await sendV3Request(
                operation: .getDataCentersConfiguration,
                path: "/api/prov/v3/sites/\(numericSiteID)/data-centers-configuration",
                apiID: trimmedID,
                apiKey: trimmedKey,
                decode: ImpervaDataCentersResponse.self
            )
            return .success(response.configurations)
        } catch let error as ImpervaError {
            return .failure(error)
        } catch {
            return .failure(.invalidResponse)
        }
    }

    func updateDataCenters(
        siteID: String,
        request: ImpervaDataCentersUpdateRequest,
        apiID: String,
        apiKey: String
    ) async -> ImpervaConfigurationUpdateResult {
        let trimmedID = apiID.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedKey = apiKey.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedSiteID = siteID.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedID.isEmpty, !trimmedKey.isEmpty else {
            return .rejected(.missingCredentials)
        }
        guard let numericSiteID = Int64(trimmedSiteID), numericSiteID >= 0 else {
            return .rejected(.invalidRequest)
        }
        let body: Data
        do {
            body = try JSONEncoder().encode(request)
        } catch {
            return .rejected(.invalidRequest)
        }

        do {
            try Task.checkCancellation()
            var urlRequest = try makeRequest(
                path: "/api/prov/v3/sites/\(numericSiteID)/data-centers-configuration",
                query: [:],
                apiID: trimmedID,
                apiKey: trimmedKey,
                method: "PUT"
            )
            urlRequest.httpBody = body
            urlRequest.setValue("application/json", forHTTPHeaderField: "Content-Type")
            let startedAt = Date()
            let (data, response) = try await session.data(for: urlRequest)
            let duration = Date().timeIntervalSince(startedAt)
            logger.debug("operation=\(ImpervaOperation.putDataCentersConfiguration.rawValue, privacy: .public) method=PUT path=\(urlRequest.url?.path ?? "", privacy: .public) status=\((response as? HTTPURLResponse)?.statusCode ?? -1, privacy: .public) duration=\(duration, privacy: .public)")
            let decoded = try handleV3Response(data: data, response: response, decode: ImpervaDataCentersResponse.self)
            return .updated(decoded.configurations)
        } catch is CancellationError {
            return .outcomeUnknown(.cancelled)
        } catch let error as URLError {
            return .outcomeUnknown(mapURLError(error))
        } catch let error as ImpervaError {
            if case .httpServerError = error {
                return .outcomeUnknown(error)
            }
            if error == .invalidResponse || error == .decodingFailed {
                return .outcomeUnknown(error)
            }
            return .rejected(error)
        } catch {
            return .outcomeUnknown(.invalidResponse)
        }
    }

    private func paginatedManagedAccounts(
        accountID: String?,
        apiID: String,
        apiKey: String
    ) async throws -> [ImpervaAccountPayload] {
        var pageNum = 0
        let pageSize = 100
        var allAccounts: [ImpervaAccountPayload] = []
        var seenPageFingerprints = Set<String>()

        while true {
            try Task.checkCancellation()
            var query: [String: String] = [
                "page_size": String(pageSize),
                "page_num": String(pageNum)
            ]
            if let accountID {
                query["account_id"] = accountID
            }

            let response = try await sendRequest(
                operation: .listManagedAccounts,
                path: "/api/prov/v1/accounts/list",
                query: query,
                apiID: apiID,
                apiKey: apiKey,
                decode: ImpervaManagedAccountsResponse.self
            )

            let ids = response.accounts.map(\.accountID).sorted().joined(separator: ",")
            let fingerprint = "\(pageNum):\(ids)"
            if seenPageFingerprints.contains(fingerprint) {
                throw ImpervaError.paginationFailed
            }
            seenPageFingerprints.insert(fingerprint)

            allAccounts.append(contentsOf: response.accounts)
            if response.accounts.count < pageSize {
                break
            }
            pageNum += 1
        }

        return allAccounts
    }

    private func paginatedSubaccounts(
        parentAccountID: String,
        apiID: String,
        apiKey: String
    ) async throws -> [ImpervaSubaccountPayload] {
        var pageNum = 0
        let pageSize = 50
        var allSubaccounts: [ImpervaSubaccountPayload] = []
        var seenPageFingerprints = Set<String>()

        while true {
            try Task.checkCancellation()
            let query = [
                "account_id": parentAccountID,
                "page_size": String(pageSize),
                "page_num": String(pageNum)
            ]

            let response = try await sendRequest(
                operation: .listSubaccounts,
                path: "/api/prov/v1/accounts/listSubAccounts",
                query: query,
                apiID: apiID,
                apiKey: apiKey,
                decode: ImpervaSubaccountsResponse.self
            )
            let subaccounts = response.resultList
            
            let ids = subaccounts.map(\.subAccountID).sorted().joined(separator: ",")
            let fingerprint = "\(pageNum):\(ids)"
            if seenPageFingerprints.contains(fingerprint) {
                throw ImpervaError.paginationFailed
            }
            seenPageFingerprints.insert(fingerprint)

            allSubaccounts.append(contentsOf: subaccounts)
            if subaccounts.count < pageSize {
                break
            }
            pageNum += 1
        }

        return allSubaccounts
    }

    private func sendRequest<T: Decodable>(
        operation: ImpervaOperation,
        path: String,
        query: [String: String],
        apiID: String,
        apiKey: String,
        decode: T.Type
    ) async throws -> T {
        try await executeWithRetry { [self] in
            let request = try makeRequest(path: path, query: query, apiID: apiID, apiKey: apiKey)
            let startedAt = Date()
            let (data, response) = try await session.data(for: request)
            let duration = Date().timeIntervalSince(startedAt)
            logger.debug("operation=\(operation.rawValue, privacy: .public) method=POST path=\(path, privacy: .public) status=\((response as? HTTPURLResponse)?.statusCode ?? -1, privacy: .public) duration=\(duration, privacy: .public)")
            return try handleResponse(data: data, response: response, decode: decode)
        }
    }

    private func sendArrayRequest<T: Decodable>(
        operation: ImpervaOperation,
        path: String,
        query: [String: String],
        apiID: String,
        apiKey: String,
        decode: T.Type
    ) async throws -> T {
        try await executeWithRetry { [self] in
            let request = try makeRequest(path: path, query: query, apiID: apiID, apiKey: apiKey)
            let startedAt = Date()
            let (data, response) = try await session.data(for: request)
            let duration = Date().timeIntervalSince(startedAt)
            logger.debug("operation=\(operation.rawValue, privacy: .public) method=POST path=\(path, privacy: .public) status=\((response as? HTTPURLResponse)?.statusCode ?? -1, privacy: .public) duration=\(duration, privacy: .public)")
            return try handleArrayOrErrorResponse(data: data, response: response, decode: decode)
        }
    }

    private func sendV3Request<T: Decodable>(
        operation: ImpervaOperation,
        path: String,
        apiID: String,
        apiKey: String,
        decode: T.Type
    ) async throws -> T {
        try await executeWithRetry { [self] in
            let request = try makeRequest(path: path, query: [:], apiID: apiID, apiKey: apiKey, method: "GET")
            let startedAt = Date()
            let (data, response) = try await session.data(for: request)
            let duration = Date().timeIntervalSince(startedAt)
            logger.debug("operation=\(operation.rawValue, privacy: .public) method=GET path=\(path, privacy: .public) status=\((response as? HTTPURLResponse)?.statusCode ?? -1, privacy: .public) duration=\(duration, privacy: .public)")
            return try handleV3Response(data: data, response: response, decode: decode)
        }
    }

    private func makeRequest(
        path: String,
        query: [String: String],
        apiID: String,
        apiKey: String,
        method: String = "POST"
    ) throws -> URLRequest {
        guard let baseURL else {
            throw ImpervaError.invalidRequest
        }

        guard path.hasPrefix("/api/") else {
            throw ImpervaError.invalidRequest
        }

        guard var components = URLComponents(url: baseURL.appendingPathComponent(path), resolvingAgainstBaseURL: false) else {
            throw ImpervaError.invalidRequest
        }

        if !query.isEmpty {
            components.queryItems = query
                .sorted(by: { $0.key < $1.key })
                .map { URLQueryItem(name: $0.key, value: $0.value) }
        } else {
            components.queryItems = nil
        }

        guard let url = components.url, url.scheme == "https", url.host == baseURL.host else {
            throw ImpervaError.invalidRequest
        }

        var request = URLRequest(url: url)
        request.httpMethod = method
        if method == "POST" {
            request.httpBody = Data()
        }
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        request.setValue(apiID, forHTTPHeaderField: "x-API-Id")
        request.setValue(apiKey, forHTTPHeaderField: "x-API-Key")
        return request
    }

    private func handleV3Response<T: Decodable>(
        data: Data,
        response: URLResponse,
        decode: T.Type
    ) throws -> T {
        guard let http = response as? HTTPURLResponse else {
            throw ImpervaError.invalidResponse
        }
        guard (200...299).contains(http.statusCode) else {
            if http.statusCode == 404 {
                throw ImpervaError.resourceNotFound
            }
            if http.statusCode == 400 || http.statusCode == 406 {
                // Parse only to recognize the documented v3 error envelope; never expose its details.
                _ = try? JSONDecoder().decode(ImpervaV3ErrorResponse.self, from: data)
                throw ImpervaError.invalidRequest
            }
            throw mapHTTPError(statusCode: http.statusCode, data: data, headers: http.allHeaderFields)
        }

        do {
            return try JSONDecoder().decode(T.self, from: data)
        } catch {
            throw ImpervaError.decodingFailed
        }
    }

    private func handleResponse<T: Decodable>(
        data: Data,
        response: URLResponse,
        decode: T.Type
    ) throws -> T {
        guard let http = response as? HTTPURLResponse else {
            throw ImpervaError.invalidResponse
        }

        guard (200...299).contains(http.statusCode) else {
            throw mapHTTPError(statusCode: http.statusCode, data: data, headers: http.allHeaderFields)
        }

        let decoder = JSONDecoder()
        // Recognize API errors before decoding a success response.
        if let apiResult = try? decoder.decode(ImpervaAPIResult.self, from: data),
           apiResult.res != 0 {
            throw mapAPIResultCode(apiResult.res)
        }

        do {
            let decoded = try decoder.decode(T.self, from: data)
            if let result = decoded as? ImpervaAPIResult, result.res != 0 {
                throw mapAPIResultCode(result.res)
            }
            if let status = decoded as? ImpervaAccountStatusResponse, status.res != 0 {
                throw mapAPIResultCode(status.res)
            }
            if let list = decoded as? ImpervaManagedAccountsResponse, list.res != 0 {
                throw mapAPIResultCode(list.res)
            }
            if let sites = decoded as? ImpervaSitesResponse, sites.res != 0 {
                throw mapAPIResultCode(sites.res)
            }
            return decoded
        } catch let error as ImpervaError {
            throw error
        } catch {
            throw ImpervaError.decodingFailed
        }
    }

    private func handleArrayOrErrorResponse<T: Decodable>(
        data: Data,
        response: URLResponse,
        decode: T.Type
    ) throws -> T {
        guard let http = response as? HTTPURLResponse else {
            throw ImpervaError.invalidResponse
        }

        guard (200...299).contains(http.statusCode) else {
            throw mapHTTPError(statusCode: http.statusCode, data: data, headers: http.allHeaderFields)
        }

        let decoder = JSONDecoder()
        if let decoded = try? decoder.decode(T.self, from: data) {
            return decoded
        }

        if let apiError = try? decoder.decode(ImpervaAPIResult.self, from: data), apiError.res != 0 {
            throw mapAPIResultCode(apiError.res)
        }

        throw ImpervaError.decodingFailed
    }

    private func mapHTTPError(statusCode: Int, data: Data, headers: [AnyHashable: Any]) -> ImpervaError {
        if statusCode == 429 {
            let retryAfterHeader = headers.first(where: { ($0.key as? String)?.lowercased() == "retry-after" })?.value as? String
            return .rateLimited(retryAfter: TimeInterval(retryAfterHeader ?? ""))
        }
        if statusCode == 401 {
            return .httpAuthenticationFailed
        }
        if statusCode == 403 {
            return .httpAuthorizationFailed
        }
        if statusCode >= 500 {
            return .httpServerError
        }

        if let apiError = try? JSONDecoder().decode(ImpervaAPIResult.self, from: data), apiError.res != 0 {
            return mapAPIResultCode(apiError.res)
        }

        return .invalidResponse
    }

    private func mapAPIResultCode(_ code: Int) -> ImpervaError {
        switch code {
        case 9415:
            return .operationNotAllowed
        case 9403:
            return .httpAuthorizationFailed
        case 2:
            return .invalidRequest
        default:
            return .apiFailure(code: code)
        }
    }

    private func executeWithRetry<T>(_ operation: () async throws -> T) async throws -> T {
        var attempt = 0
        while true {
            do {
                return try await operation()
            } catch let error as ImpervaError {
                if !error.isRetryable || attempt >= 2 {
                    throw error
                }

                attempt += 1
                let backoff = UInt64(pow(2.0, Double(attempt)) * 200_000_000)
                try Task.checkCancellation()
                try await Task.sleep(nanoseconds: backoff)
            } catch is CancellationError {
                throw ImpervaError.cancelled
            } catch let urlError as URLError {
                let mapped = mapURLError(urlError)
                if !mapped.isRetryable || attempt >= 2 {
                    throw mapped
                }

                attempt += 1
                let backoff = UInt64(pow(2.0, Double(attempt)) * 200_000_000)
                try Task.checkCancellation()
                try await Task.sleep(nanoseconds: backoff)
            } catch {
                if attempt >= 2 {
                    throw ImpervaError.invalidResponse
                }
                attempt += 1
                try Task.checkCancellation()
                try await Task.sleep(nanoseconds: 200_000_000)
            }
        }
    }

    private func mapURLError(_ error: URLError) -> ImpervaError {
        switch error.code {
        case .timedOut:
            return .timeout
        case .cancelled:
            return .cancelled
        case .cannotConnectToHost, .networkConnectionLost, .notConnectedToInternet, .dnsLookupFailed:
            return .networkUnavailable
        case .secureConnectionFailed, .serverCertificateHasBadDate, .serverCertificateUntrusted, .serverCertificateHasUnknownRoot, .serverCertificateNotYetValid, .clientCertificateRejected, .clientCertificateRequired:
            return .tlsFailure
        case .httpTooManyRedirects, .redirectToNonExistentLocation:
            return .unexpectedRedirect
        default:
            return .networkUnavailable
        }
    }
}

struct FixtureImpervaClient: ImpervaClient {
    func validateCredentials(apiID: String, apiKey: String) async -> Result<Void, ImpervaError> {
        guard !apiID.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
              !apiKey.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            return .failure(.missingCredentials)
        }
        if apiID.lowercased().contains("forbidden") { return .failure(.httpAuthorizationFailed) }
        if apiID.lowercased().contains("invalid") || apiKey.lowercased().contains("invalid") {
            return .failure(.httpAuthenticationFailed)
        }
        return .success(())
    }

    func discoverAccounts(apiID: String, apiKey: String) async -> Result<ImpervaDiscoveryResult, ImpervaError> {
        guard case .success = await validateCredentials(apiID: apiID, apiKey: apiKey) else {
            return .failure(.httpAuthenticationFailed)
        }
        let root = ImpervaDiscoveredAccount(accountID: "1000", name: "Primary Account", parentAccountID: nil)
        let childA = ImpervaDiscoveredAccount(accountID: "1001", name: "Subaccount A", parentAccountID: "1000")
        let childB = ImpervaDiscoveredAccount(accountID: "1002", name: "Subaccount B", parentAccountID: "1000")
        return .success(ImpervaDiscoveryResult(accounts: [root, childA, childB], isPartial: false, partialFailureMessage: nil))
    }

    func discoverSites(accountID: String, apiID: String, apiKey: String, onProgress: @MainActor @Sendable ([Site]) -> Void) async -> Result<ImpervaSitesDiscoveryResult, ImpervaError> {
        guard case .success = await validateCredentials(apiID: apiID, apiKey: apiKey) else {
            return .failure(.httpAuthenticationFailed)
        }
        let sites = Site.sortedAlphabetically([
            Site(siteID: "5001", domainName: "alpha.example.test", ownerAccountID: accountID),
            Site(siteID: "5002", domainName: "beta.example.test", ownerAccountID: accountID)
        ])
        onProgress(sites)
        return .success(ImpervaSitesDiscoveryResult(sites: sites, isPartial: false, partialFailureMessage: nil))
    }

    func discoverDataCenters(siteID: String, apiID: String, apiKey: String) async -> Result<[ImpervaDataCentersConfiguration], ImpervaError> {
        guard case .success = await validateCredentials(apiID: apiID, apiKey: apiKey) else {
            return .failure(.httpAuthenticationFailed)
        }
        if apiID.lowercased().contains("editable") {
            let center = ImpervaDataCenterConfiguration(
                name: "Primary", id: 7001, ipMode: "MULTIPLE_IP", webServersPerServer: 1,
                lbAlgorithm: "RANDOM", weight: nil, isEnabled: true, isActive: true,
                isContent: false, isRestOfTheWorld: false, geoLocations: nil, originPop: nil,
                servers: [ImpervaOriginServerConfiguration(address: "192.0.2.10", id: 8101, isEnabled: true, serverMode: "ACTIVE", weight: nil)]
            )
            return .success([ImpervaDataCentersConfiguration(
                lbAlgorithm: "BEST_CONNECTION_TIME", failOverRequiredMonitors: "MOST",
                dataCenterMode: "SINGLE_DC", minAvailableServersForDataCenterUp: 1,
                isPersistent: true, dataCenters: [center]
            )])
        }
        let primary = ImpervaDataCenterConfiguration(
            name: "Primary", id: 7001, ipMode: "MULTIPLE_IP", webServersPerServer: 1,
            lbAlgorithm: "WEIGHTED", weight: 60, isEnabled: true, isActive: true,
            isContent: false, isRestOfTheWorld: false, geoLocations: ["NORTH_AMERICA"], originPop: nil,
            servers: [
                ImpervaOriginServerConfiguration(address: "192.0.2.10", id: 8101, isEnabled: true, serverMode: "ACTIVE", weight: 60),
                ImpervaOriginServerConfiguration(address: "192.0.2.11", id: 8102, isEnabled: true, serverMode: "ACTIVE", weight: 40)
            ]
        )
        let secondary = ImpervaDataCenterConfiguration(
            name: "Secondary", id: 7002, ipMode: "MULTIPLE_IP", webServersPerServer: 1,
            lbAlgorithm: "WEIGHTED", weight: 40, isEnabled: true, isActive: true,
            isContent: false, isRestOfTheWorld: false, geoLocations: ["EUROPE"], originPop: nil,
            servers: [ImpervaOriginServerConfiguration(address: "198.51.100.20", id: 8201, isEnabled: true, serverMode: "ACTIVE", weight: 100)]
        )
        return .success([ImpervaDataCentersConfiguration(
            lbAlgorithm: "GEO_PREFERRED", failOverRequiredMonitors: "MOST", dataCenterMode: "MULTIPLE_DC",
            minAvailableServersForDataCenterUp: 1, isPersistent: true, dataCenters: [primary, secondary]
        )])
    }

    func updateDataCenters(siteID: String, request: ImpervaDataCentersUpdateRequest, apiID: String, apiKey: String) async -> ImpervaConfigurationUpdateResult {
        guard case .success = await validateCredentials(apiID: apiID, apiKey: apiKey) else {
            return .rejected(.httpAuthenticationFailed)
        }
        return .updated([])
    }
}
