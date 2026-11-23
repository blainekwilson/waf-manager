import Foundation

enum ImpervaOperation: String {
    case getAccountStatus = "Get Account Status"
    case listManagedAccounts = "List Managed Accounts"
    case listSubaccounts = "List Subaccounts"
    case listSites = "List Sites"
    case getDataCentersConfiguration = "Get Data Centers Configuration"
    case putDataCentersConfiguration = "Update Data Centers Configuration"
}

struct ImpervaAPIResult: Decodable {
    let res: Int
    let resMessage: String?

    enum CodingKeys: String, CodingKey {
        case res
        case resMessage = "res_message"
    }
}

struct ImpervaAccountStatusResponse: Decodable {
    let res: Int
    let resMessage: String?
    let account: ImpervaAccountPayload?

    enum CodingKeys: String, CodingKey {
        case res
        case resMessage = "res_message"
        case account
    }
}

struct ImpervaManagedAccountsResponse: Decodable {
    let res: Int
    let resMessage: String?
    let accounts: [ImpervaAccountPayload]

    enum CodingKeys: String, CodingKey {
        case res
        case resMessage = "res_message"
        case accounts
    }
}

struct ImpervaSitesResponse: Decodable {
    let res: Int
    let resMessage: String?
    let sites: [ImpervaSitePayload]

    enum CodingKeys: String, CodingKey {
        case res
        case resMessage = "res_message"
        case sites
        case legacySites = "ApiResultSiteStatus"
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        res = try container.decode(Int.self, forKey: .res)
        resMessage = try container.decodeIfPresent(String.self, forKey: .resMessage)
        if let sites = try container.decodeIfPresent([ImpervaSitePayload].self, forKey: .sites) {
            self.sites = sites
        } else {
            self.sites = try container.decode([ImpervaSitePayload].self, forKey: .legacySites)
        }
    }
}

struct ImpervaSitePayload: Decodable {
    let siteID: String
    let domain: String
    let ownerAccountID: String?

    enum CodingKeys: String, CodingKey {
        case siteID = "site_id"
        case domain
        case ownerAccountID = "account_id"
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        if let numericID = try? container.decode(Int64.self, forKey: .siteID) {
            siteID = String(numericID)
        } else if let stringID = try? container.decode(String.self, forKey: .siteID), !stringID.isEmpty {
            siteID = stringID
        } else {
            throw DecodingError.keyNotFound(
                CodingKeys.siteID,
                DecodingError.Context(codingPath: decoder.codingPath, debugDescription: "Missing site_id")
            )
        }
        domain = try container.decode(String.self, forKey: .domain)

        if let numericOwnerID = try? container.decode(Int64.self, forKey: .ownerAccountID) {
            ownerAccountID = String(numericOwnerID)
        } else {
            ownerAccountID = try? container.decode(String.self, forKey: .ownerAccountID)
        }
    }

    var site: Site {
        Site(siteID: siteID, domainName: domain, ownerAccountID: ownerAccountID)
    }
}

/// Direct v3 response. Unlike v1 operations, this endpoint has no `res` envelope.
struct ImpervaDataCentersResponse: Decodable {
    let data: [ImpervaDataCentersConfiguration]

    var configurations: [ImpervaDataCentersConfiguration] { data }
}

struct ImpervaDataCentersConfiguration: Codable, Equatable {
    let lbAlgorithm: String?
    let failOverRequiredMonitors: String?
    let dataCenterMode: String?
    let minAvailableServersForDataCenterUp: Int?
    let kickStartURL: String?
    let kickStartUser: String?
    let kickStartPass: String?
    let isPersistent: Bool?
    let dataCenters: [ImpervaDataCenterConfiguration]?
    let additionalProperties: [String: ImpervaJSONValue]

    private enum CodingKeys: String, CodingKey, CaseIterable {
        case lbAlgorithm
        case failOverRequiredMonitors
        case dataCenterMode
        case minAvailableServersForDataCenterUp
        case kickStartURL
        case kickStartUser
        case kickStartPass
        case isPersistent
        case dataCenters
    }

    init(
        lbAlgorithm: String? = nil,
        failOverRequiredMonitors: String? = nil,
        dataCenterMode: String? = nil,
        minAvailableServersForDataCenterUp: Int? = nil,
        kickStartURL: String? = nil,
        kickStartUser: String? = nil,
        kickStartPass: String? = nil,
        isPersistent: Bool? = nil,
        dataCenters: [ImpervaDataCenterConfiguration]? = nil,
        additionalProperties: [String: ImpervaJSONValue] = [:]
    ) {
        self.lbAlgorithm = lbAlgorithm
        self.failOverRequiredMonitors = failOverRequiredMonitors
        self.dataCenterMode = dataCenterMode
        self.minAvailableServersForDataCenterUp = minAvailableServersForDataCenterUp
        self.kickStartURL = kickStartURL
        self.kickStartUser = kickStartUser
        self.kickStartPass = kickStartPass
        self.isPersistent = isPersistent
        self.dataCenters = dataCenters
        self.additionalProperties = additionalProperties
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        lbAlgorithm = try container.decodeIfPresent(String.self, forKey: .lbAlgorithm)
        failOverRequiredMonitors = try container.decodeIfPresent(String.self, forKey: .failOverRequiredMonitors)
        dataCenterMode = try container.decodeIfPresent(String.self, forKey: .dataCenterMode)
        minAvailableServersForDataCenterUp = try container.decodeIfPresent(Int.self, forKey: .minAvailableServersForDataCenterUp)
        kickStartURL = try container.decodeIfPresent(String.self, forKey: .kickStartURL)
        kickStartUser = try container.decodeIfPresent(String.self, forKey: .kickStartUser)
        kickStartPass = try container.decodeIfPresent(String.self, forKey: .kickStartPass)
        isPersistent = try container.decodeIfPresent(Bool.self, forKey: .isPersistent)
        dataCenters = try container.decodeIfPresent([ImpervaDataCenterConfiguration].self, forKey: .dataCenters)
        additionalProperties = try decodeAdditionalProperties(from: decoder, knownKeys: Set(CodingKeys.allCases.map(\.stringValue)))
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encodeIfPresent(lbAlgorithm, forKey: .lbAlgorithm)
        try container.encodeIfPresent(failOverRequiredMonitors, forKey: .failOverRequiredMonitors)
        try container.encodeIfPresent(dataCenterMode, forKey: .dataCenterMode)
        try container.encodeIfPresent(minAvailableServersForDataCenterUp, forKey: .minAvailableServersForDataCenterUp)
        try container.encodeIfPresent(kickStartURL, forKey: .kickStartURL)
        try container.encodeIfPresent(kickStartUser, forKey: .kickStartUser)
        try container.encodeIfPresent(kickStartPass, forKey: .kickStartPass)
        try container.encodeIfPresent(isPersistent, forKey: .isPersistent)
        try container.encodeIfPresent(dataCenters, forKey: .dataCenters)
        try encodeAdditionalProperties(additionalProperties, knownKeys: Set(CodingKeys.allCases.map(\.stringValue)), to: encoder)
    }
}

struct ImpervaDataCenterConfiguration: Codable, Equatable {
    let name: String?
    let id: Int64?
    let ipMode: String?
    let webServersPerServer: Int?
    let lbAlgorithm: String?
    let weight: Int?
    let isEnabled: Bool?
    let isActive: Bool?
    let isContent: Bool?
    let isRestOfTheWorld: Bool?
    let geoLocations: [String]?
    let originPop: String?
    let servers: [ImpervaOriginServerConfiguration]?
    let additionalProperties: [String: ImpervaJSONValue]

    private enum CodingKeys: String, CodingKey, CaseIterable {
        case name
        case id
        case ipMode
        case webServersPerServer
        case lbAlgorithm
        case weight
        case isEnabled
        case isActive
        case isContent
        case isRestOfTheWorld
        case geoLocations
        case originPop
        case servers
    }

    init(
        name: String? = nil,
        id: Int64? = nil,
        ipMode: String? = nil,
        webServersPerServer: Int? = nil,
        lbAlgorithm: String? = nil,
        weight: Int? = nil,
        isEnabled: Bool? = nil,
        isActive: Bool? = nil,
        isContent: Bool? = nil,
        isRestOfTheWorld: Bool? = nil,
        geoLocations: [String]? = nil,
        originPop: String? = nil,
        servers: [ImpervaOriginServerConfiguration]? = nil,
        additionalProperties: [String: ImpervaJSONValue] = [:]
    ) {
        self.name = name
        self.id = id
        self.ipMode = ipMode
        self.webServersPerServer = webServersPerServer
        self.lbAlgorithm = lbAlgorithm
        self.weight = weight
        self.isEnabled = isEnabled
        self.isActive = isActive
        self.isContent = isContent
        self.isRestOfTheWorld = isRestOfTheWorld
        self.geoLocations = geoLocations
        self.originPop = originPop
        self.servers = servers
        self.additionalProperties = additionalProperties
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        name = try container.decodeIfPresent(String.self, forKey: .name)
        id = try container.decodeIfPresent(Int64.self, forKey: .id)
        ipMode = try container.decodeIfPresent(String.self, forKey: .ipMode)
        webServersPerServer = try container.decodeIfPresent(Int.self, forKey: .webServersPerServer)
        lbAlgorithm = try container.decodeIfPresent(String.self, forKey: .lbAlgorithm)
        weight = try container.decodeIfPresent(Int.self, forKey: .weight)
        isEnabled = try container.decodeIfPresent(Bool.self, forKey: .isEnabled)
        isActive = try container.decodeIfPresent(Bool.self, forKey: .isActive)
        isContent = try container.decodeIfPresent(Bool.self, forKey: .isContent)
        isRestOfTheWorld = try container.decodeIfPresent(Bool.self, forKey: .isRestOfTheWorld)
        geoLocations = try container.decodeIfPresent([String].self, forKey: .geoLocations)
        originPop = try container.decodeIfPresent(String.self, forKey: .originPop)
        servers = try container.decodeIfPresent([ImpervaOriginServerConfiguration].self, forKey: .servers)
        additionalProperties = try decodeAdditionalProperties(from: decoder, knownKeys: Set(CodingKeys.allCases.map(\.stringValue)))
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encodeIfPresent(name, forKey: .name)
        try container.encodeIfPresent(id, forKey: .id)
        try container.encodeIfPresent(ipMode, forKey: .ipMode)
        try container.encodeIfPresent(webServersPerServer, forKey: .webServersPerServer)
        try container.encodeIfPresent(lbAlgorithm, forKey: .lbAlgorithm)
        try container.encodeIfPresent(weight, forKey: .weight)
        try container.encodeIfPresent(isEnabled, forKey: .isEnabled)
        try container.encodeIfPresent(isActive, forKey: .isActive)
        try container.encodeIfPresent(isContent, forKey: .isContent)
        try container.encodeIfPresent(isRestOfTheWorld, forKey: .isRestOfTheWorld)
        try container.encodeIfPresent(geoLocations, forKey: .geoLocations)
        try container.encodeIfPresent(originPop, forKey: .originPop)
        try container.encodeIfPresent(servers, forKey: .servers)
        try encodeAdditionalProperties(additionalProperties, knownKeys: Set(CodingKeys.allCases.map(\.stringValue)), to: encoder)
    }
}

struct ImpervaOriginServerConfiguration: Codable, Equatable {
    let address: String?
    let id: Int64?
    let isEnabled: Bool?
    let serverMode: String?
    let weight: Int?
    let additionalProperties: [String: ImpervaJSONValue]

    private enum CodingKeys: String, CodingKey, CaseIterable {
        case address
        case id
        case isEnabled
        case serverMode
        case weight
    }

    init(
        address: String? = nil,
        id: Int64? = nil,
        isEnabled: Bool? = nil,
        serverMode: String? = nil,
        weight: Int? = nil,
        additionalProperties: [String: ImpervaJSONValue] = [:]
    ) {
        self.address = address
        self.id = id
        self.isEnabled = isEnabled
        self.serverMode = serverMode
        self.weight = weight
        self.additionalProperties = additionalProperties
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        address = try container.decodeIfPresent(String.self, forKey: .address)
        id = try container.decodeIfPresent(Int64.self, forKey: .id)
        isEnabled = try container.decodeIfPresent(Bool.self, forKey: .isEnabled)
        serverMode = try container.decodeIfPresent(String.self, forKey: .serverMode)
        weight = try container.decodeIfPresent(Int.self, forKey: .weight)
        additionalProperties = try decodeAdditionalProperties(from: decoder, knownKeys: Set(CodingKeys.allCases.map(\.stringValue)))
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encodeIfPresent(address, forKey: .address)
        try container.encodeIfPresent(id, forKey: .id)
        try container.encodeIfPresent(isEnabled, forKey: .isEnabled)
        try container.encodeIfPresent(serverMode, forKey: .serverMode)
        try container.encodeIfPresent(weight, forKey: .weight)
        try encodeAdditionalProperties(additionalProperties, knownKeys: Set(CodingKeys.allCases.map(\.stringValue)), to: encoder)
    }
}

struct ImpervaDataCentersUpdateRequest: Encodable, Equatable {
    let data: [ImpervaDataCentersConfigurationUpdate]
}

enum ImpervaConfigurationUpdateResult: Equatable {
    case updated([ImpervaDataCentersConfiguration])
    case rejected(ImpervaError)
    case outcomeUnknown(ImpervaError)
}

private func decodeAdditionalProperties(from decoder: Decoder, knownKeys: Set<String>) throws -> [String: ImpervaJSONValue] {
    let container = try decoder.container(keyedBy: ImpervaDynamicCodingKey.self)
    var properties: [String: ImpervaJSONValue] = [:]
    for key in container.allKeys where !knownKeys.contains(key.stringValue) {
        properties[key.stringValue] = try container.decode(ImpervaJSONValue.self, forKey: key)
    }
    return properties
}

private func encodeAdditionalProperties(
    _ properties: [String: ImpervaJSONValue],
    knownKeys: Set<String>,
    to encoder: Encoder
) throws {
    var container = encoder.container(keyedBy: ImpervaDynamicCodingKey.self)
    for (key, value) in properties where !knownKeys.contains(key) {
        try container.encode(value, forKey: ImpervaDynamicCodingKey(key))
    }
}

/// Structured v3 error body. Its contents are intentionally not shown in UI errors or logs.
struct ImpervaV3ErrorResponse: Decodable {
    let errors: [ImpervaV3Error]
}

struct ImpervaV3Error: Decodable {
    let id: String?
    let status: String?
    let code: String?
    let message: String?
    let title: String?
    let detail: String?
    let field: String?
}

struct ImpervaSitesDiscoveryResult {
    let sites: [Site]
    let isPartial: Bool
    let partialFailureMessage: String?
}

struct ImpervaAccountPayload: Decodable {
    let accountID: String
    let name: String?

    enum CodingKeys: String, CodingKey {
        case accountID = "account_id"
        case accountName = "account_name"
        case userName = "user_name"
        case name
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        if let numericID = try? container.decode(Int64.self, forKey: .accountID) {
            accountID = String(numericID)
        } else if let stringID = try? container.decode(String.self, forKey: .accountID), !stringID.isEmpty {
            accountID = stringID
        } else {
            throw DecodingError.keyNotFound(
                CodingKeys.accountID,
                DecodingError.Context(
                    codingPath: decoder.codingPath,
                    debugDescription: "Missing account_id"
                )
            )
        }

        name = (try? container.decodeIfPresent(String.self, forKey: .accountName))
            ?? (try? container.decodeIfPresent(String.self, forKey: .userName))
            ?? (try? container.decodeIfPresent(String.self, forKey: .name))
    }
}

struct ImpervaSubaccountPayload: Decodable {
    let subAccountID: String
    let subAccountName: String?

    enum CodingKeys: String, CodingKey {
        case subAccountID = "sub_account_id"
        case subAccountName = "sub_account_name"
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        if let numericID = try? container.decode(Int64.self, forKey: .subAccountID) {
            subAccountID = String(numericID)
        } else if let stringID = try? container.decode(String.self, forKey: .subAccountID), !stringID.isEmpty {
            subAccountID = stringID
        } else {
            throw DecodingError.keyNotFound(
                CodingKeys.subAccountID,
                DecodingError.Context(
                    codingPath: decoder.codingPath,
                    debugDescription: "Missing sub_account_id"
                )
            )
        }
        subAccountName = try? container.decodeIfPresent(String.self, forKey: .subAccountName)
    }
}

struct ImpervaDiscoveredAccount: Hashable {
    let accountID: String
    let name: String?
    let parentAccountID: String?
}

struct ImpervaDiscoveryResult {
    let accounts: [ImpervaDiscoveredAccount]
    let isPartial: Bool
    let partialFailureMessage: String?
}

struct ImpervaSubaccountsResponse: Decodable {
    let resultList: [ImpervaSubaccountPayload]

    private enum CodingKeys: String, CodingKey {
        case resultList
    }

    init(from decoder: Decoder) throws {
        if var container = try? decoder.unkeyedContainer() {
            var subaccounts: [ImpervaSubaccountPayload] = []
            while !container.isAtEnd {
                subaccounts.append(try container.decode(ImpervaSubaccountPayload.self))
            }
            resultList = subaccounts
        } else {
            let container = try decoder.container(keyedBy: CodingKeys.self)
            resultList = try container.decode([ImpervaSubaccountPayload].self, forKey: .resultList)
        }
    }
}

enum ImpervaError: Error, LocalizedError, Equatable {
    case missingCredentials
    case keychainUnavailable
    case invalidRequest
    case unexpectedRedirect
    case networkUnavailable
    case timeout
    case tlsFailure
    case httpAuthenticationFailed
    case httpAuthorizationFailed
    case rateLimited(retryAfter: TimeInterval?)
    case httpServerError
    case resourceNotFound
    case operationNotAllowed
    case apiFailure(code: Int)
    case invalidResponse
    case decodingFailed
    case cancelled
    case paginationFailed

    var isRetryable: Bool {
        switch self {
        case .networkUnavailable, .timeout, .httpServerError, .rateLimited:
            return true
        default:
            return false
        }
    }

    var isOperationUnsupported: Bool {
        if case .operationNotAllowed = self {
            return true
        }
        if case .apiFailure(let code) = self {
            return code == 9415
        }
        return false
    }

    var errorDescription: String? {
        switch self {
        case .missingCredentials:
            return "Credentials are missing."
        case .keychainUnavailable:
            return "Stored credentials are temporarily unavailable."
        case .invalidRequest, .invalidResponse, .decodingFailed:
            return "Unexpected API response from Imperva."
        case .resourceNotFound:
            return "The selected site was not found or is no longer accessible."
        case .unexpectedRedirect:
            return "Imperva returned an unexpected redirect."
        case .networkUnavailable:
            return "Unable to reach Imperva right now."
        case .timeout:
            return "The request to Imperva timed out."
        case .tlsFailure:
            return "Secure connection to Imperva failed."
        case .httpAuthenticationFailed:
            return "Authentication failed. Check API ID and API Key."
        case .httpAuthorizationFailed:
            return "Your API client does not have permission for this operation."
        case .rateLimited:
            return "Imperva rate limit reached. Please try again shortly."
        case .httpServerError:
            return "Imperva is temporarily unavailable."
        case .operationNotAllowed:
            return "This operation is not available for this account."
        case .apiFailure:
            return "Imperva returned an application error."
        case .cancelled:
            return "The request was cancelled."
        case .paginationFailed:
            return "Unable to complete API pagination safely."
        }
    }
}
