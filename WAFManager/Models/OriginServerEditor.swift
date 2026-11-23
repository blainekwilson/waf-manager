import Darwin
import Foundation

struct DataCenterEditSession: Identifiable, Equatable {
    let id: UUID
    let connectionID: UUID
    let credentialGeneration: Int
    let connectionName: String
    let accountID: String
    let accountName: String
    let ownerAccountID: String
    let ownerAccountName: String
    let siteID: String
    let siteName: String
    let originalConfiguration: [ImpervaDataCentersConfiguration]

    init(
        id: UUID = UUID(),
        connectionID: UUID,
        credentialGeneration: Int,
        connectionName: String,
        accountID: String,
        accountName: String,
        ownerAccountID: String,
        ownerAccountName: String,
        siteID: String,
        siteName: String,
        originalConfiguration: [ImpervaDataCentersConfiguration]
    ) {
        self.id = id
        self.connectionID = connectionID
        self.credentialGeneration = credentialGeneration
        self.connectionName = connectionName
        self.accountID = accountID
        self.accountName = accountName
        self.ownerAccountID = ownerAccountID
        self.ownerAccountName = ownerAccountName
        self.siteID = siteID
        self.siteName = siteName
        self.originalConfiguration = originalConfiguration
    }
}

enum EditableDataCenterMode: String, CaseIterable, Identifiable {
    case singleServer = "SINGLE_SERVER"
    case singleDataCenter = "SINGLE_DC"

    var id: String { rawValue }

    var title: String {
        switch self {
        case .singleServer:
            return "Single Origin Server"
        case .singleDataCenter:
            return "Multiple Origin Servers (Single Data Center)"
        }
    }
}

struct OriginServerDraft: Identifiable, Equatable {
    let id: UUID
    var serverID: Int64?
    var address: String
    let isEnabled: Bool?
    let serverMode: String?
    let weight: Int?
    let additionalProperties: [String: ImpervaJSONValue]

    init(
        id: UUID = UUID(),
        serverID: Int64?,
        address: String,
        isEnabled: Bool?,
        serverMode: String?,
        weight: Int?,
        additionalProperties: [String: ImpervaJSONValue] = [:]
    ) {
        self.id = id
        self.serverID = serverID
        self.address = address
        self.isEnabled = isEnabled
        self.serverMode = serverMode
        self.weight = weight
        self.additionalProperties = additionalProperties
    }

    init(configuration: ImpervaOriginServerConfiguration) {
        self.init(
            serverID: configuration.id,
            address: configuration.address ?? "",
            isEnabled: configuration.isEnabled,
            serverMode: configuration.serverMode,
            weight: configuration.weight,
            additionalProperties: configuration.additionalProperties
        )
    }


}

struct DataCenterEditDraft: Equatable {
    var mode: EditableDataCenterMode
    var originServers: [OriginServerDraft]

    init(configuration: [ImpervaDataCentersConfiguration]) throws {
        if let reason = DataCenterEditEligibility.unsupportedReason(for: configuration) {
            throw DataCenterEditError.unsupportedConfiguration(reason)
        }
        guard let dataCenter = configuration.first?.dataCenters?.first,
              let modeValue = configuration.first?.dataCenterMode,
              let mode = EditableDataCenterMode(rawValue: modeValue),
              let servers = dataCenter.servers else {
            throw DataCenterEditError.unsupportedConfiguration("The returned configuration cannot be represented safely for editing.")
        }
        self.mode = mode
        self.originServers = servers.map(OriginServerDraft.init(configuration:))
    }

    func hasChanges(comparedTo configuration: [ImpervaDataCentersConfiguration]) -> Bool {
        guard let originalRoot = configuration.first,
              let originalMode = originalRoot.dataCenterMode,
              let originalServers = originalRoot.dataCenters?.first?.servers else { return true }
        if originalMode != mode.rawValue || originalServers.count != proposedServerCount {
            return true
        }
        for (index, originalServer) in originalServers.enumerated() {
            guard originServers.indices.contains(index) else { return true }
            if originServers[index].serverID != originalServer.id || originServers[index].address != (originalServer.address ?? "") {
                return true
            }
        }
        return false
    }

    var proposedServerCount: Int {
        mode == .singleServer ? 1 : originServers.count
    }

    var isOriginServerTwoVisible: Bool {
        mode == .singleDataCenter && originServers.count > 1
    }

    mutating func addSecondOriginServer(for configuration: [ImpervaDataCentersConfiguration]) throws {
        guard mode == .singleDataCenter, originServers.count == 1 else { return }
        guard let dataCenter = configuration.first?.dataCenters?.first else {
            throw DataCenterEditError.unsupportedConfiguration("The selected data center is unavailable.")
        }
        if dataCenter.lbAlgorithm == "WEIGHTED" {
            throw DataCenterEditError.invalidProposal("Adding an origin is unavailable when origin weights must be reassigned. This release does not edit weights.")
        }

        let mode: String
        switch dataCenter.ipMode {
        case "MULTIPLE_IP":
            mode = "ACTIVE"
        case "SINGLE_IP":
            guard originServers.count == 1,
                  originServers[0].serverMode == nil || originServers[0].serverMode == "ACTIVE" else {
                throw DataCenterEditError.invalidProposal("A second SINGLE_IP origin requires the existing origin to be active.")
            }
            mode = "STANDBY"
        default:
            throw DataCenterEditError.unsupportedConfiguration("The data center's IP mode is not recognized.")
        }

        originServers.append(OriginServerDraft(
            serverID: nil,
            address: "",
            isEnabled: true,
            serverMode: mode,
            weight: nil
        ))
    }

    mutating func removeSecondOriginServer() {
        guard originServers.count > 1 else { return }
        originServers.removeLast()
    }

    func validationError(for original: [ImpervaDataCentersConfiguration]) -> String? {
        guard let root = original.first,
              let dataCenter = root.dataCenters?.first else {
            return "The original data center is no longer available."
        }
        guard let ipMode = dataCenter.ipMode,
              ipMode == "MULTIPLE_IP" || ipMode == "SINGLE_IP" else {
            return "The data center IP mode is not recognized; the configuration cannot be safely updated."
        }

        let servers = mode == .singleServer ? Array(originServers.prefix(1)) : originServers
        guard !servers.isEmpty, servers.count <= 2 else {
            return "The proposed configuration must contain one or two origin servers."
        }
        if mode == .singleServer, ipMode == "SINGLE_IP" {
            return "Imperva does not allow SINGLE_IP with SINGLE_SERVER mode."
        }

        let normalizedAddresses: [String] = []
        var canonicalAddresses = normalizedAddresses
        for (index, server) in servers.enumerated() {
            guard let normalized = OriginAddressValidator.canonicalAddress(server.address, ipMode: ipMode) else {
                return "Origin Server \(index + 1) must have a valid IP address or hostname without a URL scheme, path, or query."
            }
            if canonicalAddresses.contains(normalized) {
                return "Origin server addresses must be unique."
            }
            canonicalAddresses.append(normalized)
        }

        if ipMode == "SINGLE_IP", servers.count == 2 {
            let modes = servers.map { $0.serverMode ?? "ACTIVE" }
            guard modes.filter({ $0 == "ACTIVE" }).count == 1,
                  modes.filter({ $0 == "STANDBY" }).count == 1 else {
                return "SINGLE_IP requires one active origin and at most one standby origin."
            }
        }

        let minimumAvailable = root.minAvailableServersForDataCenterUp ?? 1
        guard minimumAvailable >= 1 else {
            return "The minimum available server requirement is invalid and cannot be changed in this release."
        }
        let availableServers = servers.filter { ($0.isEnabled ?? true) && ($0.serverMode ?? "ACTIVE") == "ACTIVE" }.count
        guard minimumAvailable <= availableServers else {
            return "The proposed configuration has fewer available origins than the existing minimum requirement."
        }

        if dataCenter.lbAlgorithm == "WEIGHTED" {
            guard servers.allSatisfy({ $0.weight != nil }) else {
                return "The weighted origin configuration is incomplete; weights are not editable in this release."
            }
        }
        return nil
    }

    func updateRequest(preserving original: [ImpervaDataCentersConfiguration]) throws -> ImpervaDataCentersUpdateRequest {
        guard original.count == 1,
              let root = original.first,
              let dataCenters = root.dataCenters,
              dataCenters.count == 1 else {
            throw DataCenterEditError.unsupportedConfiguration("Only a single data center can be edited in this release.")
        }
        if let validationError = validationError(for: original) {
            throw DataCenterEditError.invalidProposal(validationError)
        }

        let originalDataCenter = dataCenters[0]
        let proposedServers = mode == .singleServer ? Array(originServers.prefix(1)) : originServers
        let serverDTOs = proposedServers.map(ImpervaOriginServerConfigurationUpdate.init(draft:))
        let centerDTO = try ImpervaDataCenterConfigurationUpdate(configuration: originalDataCenter, servers: serverDTOs)
        let rootDTO = ImpervaDataCentersConfigurationUpdate(configuration: root, dataCenters: [centerDTO], dataCenterMode: mode.rawValue)
        return ImpervaDataCentersUpdateRequest(data: [rootDTO])
    }
}

enum DataCenterEditEligibility {
    static func unsupportedReason(for configurations: [ImpervaDataCentersConfiguration]) -> String? {
        guard configurations.count == 1,
              let configuration = configurations.first,
              let dataCenters = configuration.dataCenters,
              dataCenters.count == 1,
              let dataCenter = dataCenters.first else {
            return "This release can edit only one configuration containing exactly one data center."
        }
        guard dataCenter.name != nil, dataCenter.id != nil else {
            return "The data center name or ID is missing, so its identity cannot be safely preserved."
        }
        guard let mode = configuration.dataCenterMode,
              EditableDataCenterMode(rawValue: mode) != nil else {
            return "Only SINGLE_SERVER and SINGLE_DC configurations are editable."
        }
        guard let ipMode = dataCenter.ipMode,
              ipMode == "MULTIPLE_IP" || ipMode == "SINGLE_IP" else {
            return "The data center IP mode is missing or unsupported."
        }
        guard let servers = dataCenter.servers,
              servers.count == 1 || (mode == EditableDataCenterMode.singleDataCenter.rawValue && servers.count == 2) else {
            return "The origin server count is not supported for this editing workflow."
        }
        if mode == EditableDataCenterMode.singleServer.rawValue && servers.count != 1 {
            return "SINGLE_SERVER configurations must have exactly one origin server."
        }
        if mode == EditableDataCenterMode.singleServer.rawValue && ipMode == "SINGLE_IP" {
            return "Imperva does not allow SINGLE_IP with SINGLE_SERVER mode."
        }
        for (index, server) in servers.enumerated() {
            guard server.id != nil else {
                return "Origin Server \(index + 1) has no ID; editing is disabled to preserve server identity safely."
            }
            guard let address = server.address,
                  OriginAddressValidator.canonicalAddress(address, ipMode: ipMode) != nil else {
                return "Origin Server \(index + 1) has no valid address. Refresh the configuration before editing."
            }
        }
        if dataCenter.lbAlgorithm == "WEIGHTED",
           servers.contains(where: { $0.weight == nil }) {
            return "The weighted origin configuration is incomplete; editing could alter traffic distribution."
        }
        return nil
    }
}

enum DataCenterUpdateVerifier {
    static func matches(
        proposed: ImpervaDataCentersUpdateRequest,
        actual: [ImpervaDataCentersConfiguration]
    ) -> Bool {
        guard proposed.data.count == 1,
              actual.count == 1,
              let expectedRoot = proposed.data.first,
              let actualRoot = actual.first,
              let expectedCenters = expectedRoot.dataCenters,
              let actualCenters = actualRoot.dataCenters,
              expectedCenters.count == 1,
              actualCenters.count == 1 else { return false }

        guard expectedRoot.lbAlgorithm == actualRoot.lbAlgorithm,
              expectedRoot.failOverRequiredMonitors == actualRoot.failOverRequiredMonitors,
              expectedRoot.dataCenterMode == actualRoot.dataCenterMode,
              expectedRoot.minAvailableServersForDataCenterUp == actualRoot.minAvailableServersForDataCenterUp,
              expectedRoot.kickStartURL == actualRoot.kickStartURL,
              expectedRoot.kickStartUser == actualRoot.kickStartUser,
              expectedRoot.kickStartPass == actualRoot.kickStartPass,
              expectedRoot.isPersistent == actualRoot.isPersistent,
              expectedRoot.additionalProperties == actualRoot.additionalProperties else { return false }

        let expectedCenter = expectedCenters[0]
        let actualCenter = actualCenters[0]
        guard expectedCenter.name == actualCenter.name,
              expectedCenter.id == actualCenter.id,
              expectedCenter.ipMode == actualCenter.ipMode,
              expectedCenter.webServersPerServer == actualCenter.webServersPerServer,
              expectedCenter.lbAlgorithm == actualCenter.lbAlgorithm,
              expectedCenter.weight == actualCenter.weight,
              expectedCenter.isEnabled == actualCenter.isEnabled,
              expectedCenter.isActive == actualCenter.isActive,
              expectedCenter.isContent == actualCenter.isContent,
              expectedCenter.isRestOfTheWorld == actualCenter.isRestOfTheWorld,
              expectedCenter.geoLocations == actualCenter.geoLocations,
              expectedCenter.originPop == actualCenter.originPop,
              expectedCenter.additionalProperties == actualCenter.additionalProperties,
              expectedCenter.servers.count == actualCenter.servers?.count,
              let actualServers = actualCenter.servers,
              let ipMode = actualCenter.ipMode else { return false }

        for (index, expected) in expectedCenter.servers.enumerated() {
            let actual = actualServers[index]
            let expectedAddress = OriginAddressValidator.canonicalAddress(expected.address, ipMode: ipMode)
            let actualAddress = actual.address.flatMap { OriginAddressValidator.canonicalAddress($0, ipMode: ipMode) }
            guard expectedAddress != nil,
                  expectedAddress == actualAddress,
                  expected.isEnabled == actual.isEnabled,
                  expected.serverMode == actual.serverMode,
                  expected.weight == actual.weight,
                  expected.additionalProperties == actual.additionalProperties else { return false }
            if let expectedID = expected.id, actual.id != expectedID { return false }
        }
        return true
    }
}

enum OriginAddressValidator {
    static func canonicalAddress(_ input: String, ipMode: String) -> String? {
        let value = input.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !value.isEmpty,
              value == input.trimmingCharacters(in: .newlines),
              !value.contains(where: { $0.isWhitespace || $0.isNewline }),
              !value.contains("://"),
              !value.contains("/"),
              !value.contains("?"),
              !value.contains("#"),
              !value.contains("@") else { return nil }

        let unbracketed = value.hasPrefix("[") && value.hasSuffix("]")
            ? String(value.dropFirst().dropLast())
            : value
        if let canonicalIP = canonicalIPAddress(unbracketed) {
            return canonicalIP
        }
        guard ipMode == "MULTIPLE_IP",
              !value.contains(":"),
              value.count <= 253,
              !value.hasPrefix("."),
              !value.hasSuffix("."),
              !value.contains("..") else { return nil }

        let labels = value.split(separator: ".", omittingEmptySubsequences: false)
        guard !labels.isEmpty,
              labels.allSatisfy({ label in
                  label.count <= 63
                      && !label.isEmpty
                      && label.first != "-"
                      && label.last != "-"
                      && label.allSatisfy { $0.isASCII && ($0.isLetter || $0.isNumber || $0 == "-") }
              }) else { return nil }
        return "host:\(value.lowercased())"
    }

    static func canonicalIPAddress(_ value: String) -> String? {
        var ipv4 = in_addr()
        let isIPv4 = value.withCString { inet_pton(AF_INET, $0, &ipv4) == 1 }
        if isIPv4 {
            var buffer = [CChar](repeating: 0, count: Int(INET_ADDRSTRLEN))
            guard inet_ntop(AF_INET, &ipv4, &buffer, socklen_t(buffer.count)) != nil else { return nil }
            return "ip:\(String(cString: buffer))"
        }

        var ipv6 = in6_addr()
        let isIPv6 = value.withCString { inet_pton(AF_INET6, $0, &ipv6) == 1 }
        guard isIPv6 else { return nil }
        var buffer = [CChar](repeating: 0, count: Int(INET6_ADDRSTRLEN))
        guard inet_ntop(AF_INET6, &ipv6, &buffer, socklen_t(buffer.count)) != nil else { return nil }
        return "ip:\(String(cString: buffer).lowercased())"
    }
}

enum DataCenterEditError: Error, LocalizedError, Equatable {
    case unsupportedConfiguration(String)
    case invalidProposal(String)
    case sessionExpired
    case connectionChanged
    case credentialsUnavailable
    case concurrentConfigurationChange
    case updateOutcomeUnverified
    case updateFailed(String)
    case updateInProgress

    var errorDescription: String? {
        switch self {
        case .unsupportedConfiguration(let reason), .invalidProposal(let reason), .updateFailed(let reason):
            return reason
        case .sessionExpired:
            return "This edit session has expired. Return to Data Center and start again."
        case .connectionChanged:
            return "The active connection changed. This edit session is no longer valid."
        case .credentialsUnavailable:
            return "The active connection credentials are unavailable."
        case .concurrentConfigurationChange:
            return "The data center configuration changed while you were editing. Refresh it and start again; no update was submitted."
        case .updateOutcomeUnverified:
            return "Imperva may have accepted the update, but its result could not be verified. Refresh the configuration before trying again."
        case .updateInProgress:
            return "A data center update is in progress."
        }
    }
}
