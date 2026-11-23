//
//  ContentView.swift
//  WAFManager
//
//  Created by Blaine Wilson on 11/15/26.
//

import SwiftUI

struct ContentView: View {
    @State private var manager = AppEnvironment.makeConnectionManager()

    var body: some View {
        AppRootView(manager: manager)
    }
}

#Preview {
    let metadataStore = InMemoryConnectionMetadataStore()
    let credentialStore = InMemoryCredentialStore()
    let client = FixtureImpervaClient()
    let manager = APIConnectionManager(
        metadataStore: metadataStore,
        credentialStore: credentialStore,
        accountsService: AccountsAPIService(client: client),
        sitesService: SitesAPIService(client: client),
        dataCentersService: DataCentersAPIService(client: client)
    )

    _ = try? manager.addConnection(name: "Preview Connection", apiID: "preview-id", apiKey: "preview-key")

    return AppRootView(manager: manager)
}
