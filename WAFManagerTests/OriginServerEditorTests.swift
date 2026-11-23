import Foundation
import Testing
@testable import WAFManager

@MainActor
@Suite struct OriginServerEditorTests {
    @MainActor
    private func configuration(
        mode: String = "SINGLE_DC",
        ipMode: String = "MULTIPLE_IP",
        servers: [ImpervaOriginServerConfiguration] = [
            ImpervaOriginServerConfiguration(address: "192.0.2.10", id: 8101, isEnabled: true, serverMode: "ACTIVE", weight: nil)
        ],
        minimumAvailable: Int = 1,
        centerAlgorithm: String? = "RANDOM"
    ) -> [ImpervaDataCentersConfiguration] {
        [ImpervaDataCentersConfiguration(
            lbAlgorithm: "GEO_PREFERRED",
            failOverRequiredMonitors: "MOST",
            dataCenterMode: mode,
            minAvailableServersForDataCenterUp: minimumAvailable,
            kickStartURL: "https://example.test:443/kick",
            kickStartUser: "fixture-user",
            kickStartPass: "fixture-password",
            isPersistent: true,
            dataCenters: [ImpervaDataCenterConfiguration(
                name: "Primary",
                id: 7001,
                ipMode: ipMode,
                webServersPerServer: 1,
                lbAlgorithm: centerAlgorithm,
                weight: 55,
                isEnabled: true,
                isActive: true,
                isContent: false,
                isRestOfTheWorld: true,
                geoLocations: ["NORTH_AMERICA"],
                originPop: "fixture-pop",
                servers: servers,
                additionalProperties: ["futureCenterOption": .string("keep-center")]
            )],
            additionalProperties: ["futureRootOption": .object(["enabled": .boolean(true)])]
        )]
    }

    @MainActor
    @Test func supportsSingleServerAndSingleDCOneOrTwoOrigins() throws {
        let singleServer = configuration(mode: "SINGLE_SERVER")
        let oneOrigin = configuration(mode: "SINGLE_DC")
        let twoOrigins = configuration(mode: "SINGLE_DC", servers: [
            ImpervaOriginServerConfiguration(address: "192.0.2.10", id: 8101, isEnabled: true, serverMode: "ACTIVE"),
            ImpervaOriginServerConfiguration(address: "192.0.2.11", id: 8102, isEnabled: true, serverMode: "ACTIVE")
        ])

        #expect(DataCenterEditEligibility.unsupportedReason(for: singleServer) == nil)
        #expect(DataCenterEditEligibility.unsupportedReason(for: oneOrigin) == nil)
        #expect(DataCenterEditEligibility.unsupportedReason(for: twoOrigins) == nil)
    }

    @MainActor
    @Test func unsupportedMultipleDataCentersRemainUneditable() {
        var configuration = self.configuration()
        let second = ImpervaDataCenterConfiguration(name: "Secondary", id: 7002, ipMode: "MULTIPLE_IP", servers: [])
        let root = configuration[0]
        configuration[0] = ImpervaDataCentersConfiguration(
            lbAlgorithm: root.lbAlgorithm,
            failOverRequiredMonitors: root.failOverRequiredMonitors,
            dataCenterMode: root.dataCenterMode,
            minAvailableServersForDataCenterUp: root.minAvailableServersForDataCenterUp,
            kickStartURL: root.kickStartURL,
            kickStartUser: root.kickStartUser,
            kickStartPass: root.kickStartPass,
            isPersistent: root.isPersistent,
            dataCenters: (root.dataCenters ?? []) + [second],
            additionalProperties: root.additionalProperties
        )
        #expect(DataCenterEditEligibility.unsupportedReason(for: configuration) != nil)
    }

    @MainActor
    @Test func switchingModesDoesNotCreateOrLoseDraftValues() throws {
        let original = configuration(mode: "SINGLE_SERVER")
        var draft = try DataCenterEditDraft(configuration: original)
        draft.mode = .singleDataCenter
        #expect(draft.originServers.count == 1)
        #expect(draft.originServers[0].address == "192.0.2.10")

        draft.mode = .singleServer
        draft.mode = .singleDataCenter
        #expect(draft.originServers.count == 1)
        #expect(draft.originServers[0].address == "192.0.2.10")
    }

    @MainActor
    @Test func switchingToSingleServerProposesOnlyOriginOne() throws {
        let original = configuration(mode: "SINGLE_DC", servers: [
            ImpervaOriginServerConfiguration(address: "192.0.2.10", id: 8101, isEnabled: true, serverMode: "ACTIVE"),
            ImpervaOriginServerConfiguration(address: "192.0.2.11", id: 8102, isEnabled: true, serverMode: "ACTIVE")
        ])
        var draft = try DataCenterEditDraft(configuration: original)
        draft.mode = .singleServer
        let request = try draft.updateRequest(preserving: original)
        #expect(request.data.first?.dataCenterMode == "SINGLE_SERVER")
        #expect(request.data.first?.dataCenters?.first?.servers.count == 1)
        #expect(request.data.first?.dataCenters?.first?.servers.first?.id == 8101)
    }

    @MainActor
    @Test func addingAndRemovingOriginTwoNeverRemovesOriginOne() throws {
        let original = configuration()
        var draft = try DataCenterEditDraft(configuration: original)
        #expect(draft.originServers.count == 1)
        try draft.addSecondOriginServer(for: original)
        #expect(draft.originServers.count == 2)
        #expect(draft.originServers[1].serverID == nil)
        draft.originServers[1].address = "origin.example.test"
        draft.removeSecondOriginServer()
        #expect(draft.originServers.count == 1)
        draft.removeSecondOriginServer()
        #expect(draft.originServers.count == 1)
        #expect(draft.originServers[0].serverID == 8101)
    }

    @MainActor
    @Test func addressEditsAreDirtyAndNoOpDraftIsNotDirty() throws {
        let original = configuration()
        var draft = try DataCenterEditDraft(configuration: original)
        #expect(!draft.hasChanges(comparedTo: original))
        draft.originServers[0].address = "origin.example.test"
        #expect(draft.hasChanges(comparedTo: original))
        #expect(draft.validationError(for: original) == nil)
    }

    @MainActor
    @Test func rejectsInvalidURLAndDuplicateAddresses() throws {
        let original = configuration()
        var draft = try DataCenterEditDraft(configuration: original)
        draft.originServers[0].address = "https://origin.example.test/path"
        #expect(draft.validationError(for: original) != nil)

        draft.originServers[0].address = "192.0.2.10"
        try draft.addSecondOriginServer(for: original)
        draft.originServers[1].address = "192.0.2.10"
        #expect(draft.validationError(for: original)?.contains("unique") == true)
    }

    @Test func addressValidatorAcceptsIPsAndHostnamesAndRejectsURLComponents() {
        #expect(OriginAddressValidator.canonicalAddress("192.0.2.10", ipMode: "MULTIPLE_IP") != nil)
        #expect(OriginAddressValidator.canonicalAddress("2001:db8::1", ipMode: "MULTIPLE_IP") != nil)
        #expect(OriginAddressValidator.canonicalAddress("Origin.Example.Test", ipMode: "MULTIPLE_IP") != nil)
        #expect(OriginAddressValidator.canonicalAddress("origin.example.test", ipMode: "SINGLE_IP") == nil)
        #expect(OriginAddressValidator.canonicalAddress("origin.example.test/path", ipMode: "MULTIPLE_IP") == nil)
        #expect(OriginAddressValidator.canonicalAddress("origin.example.test?x=1", ipMode: "MULTIPLE_IP") == nil)
    }

    @MainActor
    @Test func minimumAvailableRequirementIsNotSilentlyChanged() throws {
        let original = configuration(mode: "SINGLE_DC", minimumAvailable: 2)
        var draft = try DataCenterEditDraft(configuration: original)
        draft.mode = .singleServer
        #expect(draft.validationError(for: original)?.contains("minimum") == true)
    }

    @MainActor
    @Test func updateDTOPreservesUnrelatedAndUnknownFields() throws {
        let original = configuration()
        let draft = try DataCenterEditDraft(configuration: original)
        let encoded = try JSONEncoder().encode(draft.updateRequest(preserving: original))
        let object = try #require(JSONSerialization.jsonObject(with: encoded) as? [String: Any])
        let data = try #require(object["data"] as? [[String: Any]])
        let root = try #require(data.first)
        let rootUnknown = try #require(root["futureRootOption"] as? [String: Any])
        #expect((rootUnknown["enabled"] as? Bool) == true)
        #expect(root["kickStartURL"] as? String == "https://example.test:443/kick")
        let centers = try #require(root["dataCenters"] as? [[String: Any]])
        let center = try #require(centers.first)
        #expect(center["id"] as? Int == 7001)
        #expect(center["ipMode"] as? String == "MULTIPLE_IP")
        #expect(center["originPop"] as? String == "fixture-pop")
        #expect((center["futureCenterOption"] as? String) == "keep-center")
        let servers = try #require(center["servers"] as? [[String: Any]])
        #expect(servers.first?["id"] as? Int == 8101)
        #expect(servers.first?["serverMode"] as? String == "ACTIVE")
        #expect(root["additionalProperties"] == nil)
        #expect(center["additionalProperties"] == nil)
    }
}
