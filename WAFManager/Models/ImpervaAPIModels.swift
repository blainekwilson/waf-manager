import Foundation

enum ImpervaOperation: String {
    case getAccountStatus = "Get Account Status"
    case listManagedAccounts = "List Managed Accounts"
    case listSubaccounts = "List Subaccounts"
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
            return "Unable to complete account pagination safely."
        }
    }
}
