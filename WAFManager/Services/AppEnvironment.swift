import Foundation

struct AppEnvironment {
    static func makeConnectionManager() -> APIConnectionManager {
        let processInfo = ProcessInfo.processInfo
        let testSuiteID = processInfo.environment["WAFM_TEST_SUITE_ID"]

        if let testSuiteID,
           let defaults = UserDefaults(suiteName: "com.blainekwilson.WAFManager.tests.\(testSuiteID)") {
            let keyNamespace = "com.blainekwilson.WAFManager.tests.\(testSuiteID)"
            let metadataStore = UserDefaultsConnectionMetadataStore(defaults: defaults, keyNamespace: keyNamespace)
            let credentialStore = KeychainCredentialStore(serviceIdentifier: "\(keyNamespace).credentials")

            if processInfo.environment["WAFM_RESET_FIXTURES"] == "1" {
                defaults.removePersistentDomain(forName: "com.blainekwilson.WAFManager.tests.\(testSuiteID)")
            }

            let client = FixtureImpervaClient()
            return APIConnectionManager(
                metadataStore: metadataStore,
                credentialStore: credentialStore,
                accountsService: AccountsAPIService(client: client),
                sitesService: SitesAPIService(client: client),
                dataCentersService: DataCentersAPIService(client: client)
            )
        }

        let client = LiveImpervaClient()
        return APIConnectionManager(
            metadataStore: UserDefaultsConnectionMetadataStore(),
            credentialStore: KeychainCredentialStore(),
            accountsService: AccountsAPIService(client: client),
            sitesService: SitesAPIService(client: client),
            dataCentersService: DataCentersAPIService(client: client)
        )
    }
}
