import Foundation

/// PUT DTO deliberately separate from the GET models so update payloads are explicit.
struct ImpervaDataCentersConfigurationUpdate: Encodable, Equatable {
    let lbAlgorithm: String?
    let failOverRequiredMonitors: String?
    let dataCenterMode: String?
    let minAvailableServersForDataCenterUp: Int?
    let kickStartURL: String?
    let kickStartUser: String?
    let kickStartPass: String?
    let isPersistent: Bool?
    let dataCenters: [ImpervaDataCenterConfigurationUpdate]?
    let additionalProperties: [String: ImpervaJSONValue]

    private enum CodingKeys: String, CodingKey, CaseIterable {
        case lbAlgorithm, failOverRequiredMonitors, dataCenterMode
        case minAvailableServersForDataCenterUp, kickStartURL, kickStartUser
        case kickStartPass, isPersistent, dataCenters
    }

    init(
        configuration: ImpervaDataCentersConfiguration,
        dataCenters: [ImpervaDataCenterConfigurationUpdate],
        dataCenterMode: String? = nil
    ) {
        lbAlgorithm = configuration.lbAlgorithm
        failOverRequiredMonitors = configuration.failOverRequiredMonitors
        self.dataCenterMode = dataCenterMode ?? configuration.dataCenterMode
        minAvailableServersForDataCenterUp = configuration.minAvailableServersForDataCenterUp
        kickStartURL = configuration.kickStartURL
        kickStartUser = configuration.kickStartUser
        kickStartPass = configuration.kickStartPass
        isPersistent = configuration.isPersistent
        self.dataCenters = dataCenters
        additionalProperties = configuration.additionalProperties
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
        try encodeUpdateProperties(additionalProperties, knownKeys: Set(CodingKeys.allCases.map(\.stringValue)), to: encoder)
    }
}

struct ImpervaDataCenterConfigurationUpdate: Encodable, Equatable {
    let name: String
    let id: Int64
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
    let servers: [ImpervaOriginServerConfigurationUpdate]
    let additionalProperties: [String: ImpervaJSONValue]

    private enum CodingKeys: String, CodingKey, CaseIterable {
        case name, id, ipMode, webServersPerServer, lbAlgorithm, weight
        case isEnabled, isActive, isContent, isRestOfTheWorld, geoLocations
        case originPop, servers
    }

    init(configuration: ImpervaDataCenterConfiguration, servers: [ImpervaOriginServerConfigurationUpdate]) throws {
        guard let name = configuration.name, let id = configuration.id else {
            throw DataCenterEditError.unsupportedConfiguration("The data center's required name or ID is missing.")
        }
        self.name = name
        self.id = id
        ipMode = configuration.ipMode
        webServersPerServer = configuration.webServersPerServer
        lbAlgorithm = configuration.lbAlgorithm
        weight = configuration.weight
        isEnabled = configuration.isEnabled
        isActive = configuration.isActive
        isContent = configuration.isContent
        isRestOfTheWorld = configuration.isRestOfTheWorld
        geoLocations = configuration.geoLocations
        originPop = configuration.originPop
        self.servers = servers
        additionalProperties = configuration.additionalProperties
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(name, forKey: .name)
        try container.encode(id, forKey: .id)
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
        try container.encode(servers, forKey: .servers)
        try encodeUpdateProperties(additionalProperties, knownKeys: Set(CodingKeys.allCases.map(\.stringValue)), to: encoder)
    }
}

struct ImpervaOriginServerConfigurationUpdate: Encodable, Equatable {
    let address: String
    let id: Int64?
    let isEnabled: Bool?
    let serverMode: String?
    let weight: Int?
    let additionalProperties: [String: ImpervaJSONValue]

    private enum CodingKeys: String, CodingKey, CaseIterable {
        case address, id, isEnabled, serverMode, weight
    }

    init(configuration: ImpervaOriginServerConfiguration) throws {
        guard let address = configuration.address, !address.isEmpty else {
            throw DataCenterEditError.invalidProposal("An origin server address is required.")
        }
        self.address = address
        id = configuration.id
        isEnabled = configuration.isEnabled
        serverMode = configuration.serverMode
        weight = configuration.weight
        additionalProperties = configuration.additionalProperties
    }

    init(draft: OriginServerDraft) {
        address = draft.address.trimmingCharacters(in: .whitespacesAndNewlines)
        id = draft.serverID
        isEnabled = draft.isEnabled
        serverMode = draft.serverMode
        weight = draft.weight
        additionalProperties = draft.additionalProperties
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(address, forKey: .address)
        try container.encodeIfPresent(id, forKey: .id)
        try container.encodeIfPresent(isEnabled, forKey: .isEnabled)
        try container.encodeIfPresent(serverMode, forKey: .serverMode)
        try container.encodeIfPresent(weight, forKey: .weight)
        try encodeUpdateProperties(additionalProperties, knownKeys: Set(CodingKeys.allCases.map(\.stringValue)), to: encoder)
    }
}

private func encodeUpdateProperties(
    _ properties: [String: ImpervaJSONValue],
    knownKeys: Set<String>,
    to encoder: Encoder
) throws {
    var container = encoder.container(keyedBy: ImpervaDynamicCodingKey.self)
    for (key, value) in properties where !knownKeys.contains(key) {
        try container.encode(value, forKey: ImpervaDynamicCodingKey(key))
    }
}
