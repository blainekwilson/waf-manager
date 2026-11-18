import Foundation
import OSLog

protocol ImpervaClient {
    func validateCredentials(apiID: String, apiKey: String) async -> Result<Void, ImpervaError>
    func discoverAccounts(apiID: String, apiKey: String) async -> Result<ImpervaDiscoveryResult, ImpervaError>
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

    private func makeRequest(
        path: String,
        query: [String: String],
        apiID: String,
        apiKey: String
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
        request.httpMethod = "POST"
        request.httpBody = Data()
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        request.setValue(apiID, forHTTPHeaderField: "x-API-Id")
        request.setValue(apiKey, forHTTPHeaderField: "x-API-Key")
        return request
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
        
        // Check for an API error before decoding the success payload.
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
        if apiID.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || apiKey.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return .failure(.missingCredentials)
        }
        if apiID.lowercased().contains("forbidden") {
            return .failure(.httpAuthorizationFailed)
        }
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
        return .success(
            ImpervaDiscoveryResult(
                accounts: [root, childA, childB],
                isPartial: false,
                partialFailureMessage: nil
            )
        )
    }
}
