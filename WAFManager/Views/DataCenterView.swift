import SwiftUI

struct DataCenterView: View {
    @Bindable var manager: APIConnectionManager
    let site: Site
    let accountID: String
    let accountName: String
    let connectionName: String
    var onSelectDestination: (AppDestination) -> Void
    var onWAFManagerTap: () -> Void
    var onAPIKeysTap: () -> Void

    @State private var editErrorMessage: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            NavigationBanner(
                breadcrumbs: [
                    NavigationBreadcrumb(title: "WAF Manager", destination: .accounts),
                    NavigationBreadcrumb(title: connectionName, destination: .accounts),
                    NavigationBreadcrumb(
                        title: accountName,
                        destination: .sites(accountID: accountID, accountName: accountName)
                    ),
                    NavigationBreadcrumb(
                        title: site.domainName,
                        destination: .siteManagement(accountID: accountID, accountName: accountName, site: site)
                    ),
                    NavigationBreadcrumb(title: "Data Center", destination: nil)
                ],
                onSelectDestination: onSelectDestination,
                onWAFManagerTap: onWAFManagerTap,
                onAPIKeysTap: onAPIKeysTap
            )

            VStack(alignment: .leading, spacing: 4) {
                Text(site.domainName)
                    .font(.title2.weight(.semibold))
                    .accessibilityIdentifier("dataCenter.siteName")
                Text("Site ID: \(site.siteID)")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .accessibilityIdentifier("dataCenter.siteID")
            }
            .padding(.horizontal)

            HStack {
                Text("Data Center")
                    .font(.largeTitle.weight(.bold))
                    .accessibilityIdentifier("dataCenter.heading")
                Spacer()
                Button("Edit") {
                    guard let reason = editingUnavailableReason else {
                        switch manager.beginDataCenterEditSession(for: site, accountID: accountID, accountName: accountName) {
                        case .success(let session):
                            onSelectDestination(.editDataCenter(
                                accountID: accountID,
                                accountName: accountName,
                                site: site,
                                sessionID: session.id
                            ))
                        case .failure(let error):
                            editErrorMessage = error.localizedDescription
                        }
                        return
                    }
                    editErrorMessage = reason
                }
                .disabled(manager.isUpdatingDataCenters)
                .accessibilityIdentifier("dataCenter.edit")
            }
            .padding(.horizontal)

            List {
                if manager.isLoadingDataCenters && !manager.hasLoadedDataCenters {
                    HStack(spacing: 10) {
                        ProgressView()
                        Text("Loading data center configuration…")
                            .foregroundStyle(.secondary)
                    }
                    .accessibilityIdentifier("dataCenter.loading")
                }

                if let error = manager.dataCenterLoadErrorMessage {
                    VStack(alignment: .leading, spacing: 8) {
                        Text(error)
                            .foregroundStyle(.red)
                        Button("Retry") {
                            Task {
                                await manager.refreshDataCenters(siteID: site.siteID)
                            }
                        }
                        .buttonStyle(.bordered)
                        .accessibilityIdentifier("dataCenter.retry")
                    }
                }

                if manager.hasLoadedDataCenters && manager.dataCenterConfigurations.isEmpty {
                    Text("No data center configuration is available for this site.")
                        .foregroundStyle(.secondary)
                        .accessibilityIdentifier("dataCenter.empty")
                }

                ForEach(Array(manager.dataCenterConfigurations.enumerated()), id: \.offset) { index, configuration in
                    Section("Configuration") {
                        labeledField("Load balancing algorithm", value: configuration.lbAlgorithm)
                        labeledField("Failover monitor requirement", value: configuration.failOverRequiredMonitors)
                        labeledField("Data center mode", value: configuration.dataCenterMode)
                        labeledField("Minimum available servers", value: configuration.minAvailableServersForDataCenterUp.map(String.init))
                        labeledField("Kickstart URL", value: sanitizedURL(configuration.kickStartURL))
                        labeledField("Kickstart user", value: configuration.kickStartUser)
                        labeledField("Kickstart password", value: configuration.kickStartPass.map { $0.isEmpty ? "Not configured" : "Configured" })
                        labeledField("Persistent sessions", value: configuration.isPersistent.map(booleanDescription))
                    }

                    if let dataCenters = configuration.dataCenters, !dataCenters.isEmpty {
                        ForEach(Array(dataCenters.enumerated()), id: \.offset) { dataCenterIndex, dataCenter in
                            Section(dataCenter.name ?? "Data Center \(dataCenterIndex + 1)") {
                                labeledField("Data center ID", value: dataCenter.id.map(String.init))
                                labeledField("Enabled", value: dataCenter.isEnabled.map(booleanDescription))
                                labeledField("Active", value: dataCenter.isActive.map(booleanDescription))
                                labeledField("IP mode", value: dataCenter.ipMode)
                                labeledField("Load balancing algorithm", value: dataCenter.lbAlgorithm)
                                labeledField("Weight", value: dataCenter.weight.map { "\($0)%" })
                                labeledField("Web servers per origin", value: dataCenter.webServersPerServer.map(String.init))
                                labeledField("Content-only", value: dataCenter.isContent.map(booleanDescription))
                                labeledField("Rest of the world", value: dataCenter.isRestOfTheWorld.map(booleanDescription))
                                labeledField("Geo locations", value: dataCenter.geoLocations?.joined(separator: ", "))
                                labeledField("Origin PoP", value: dataCenter.originPop)

                                if let servers = dataCenter.servers, !servers.isEmpty {
                                    ForEach(Array(servers.enumerated()), id: \.offset) { serverIndex, server in
                                        VStack(alignment: .leading, spacing: 8) {
                                            Text("Origin Server \(serverIndex + 1)")
                                                .font(.subheadline.weight(.semibold))
                                            labeledField("Server ID", value: server.id.map(String.init))
                                            labeledField("Address", value: server.address)
                                            labeledField("Enabled", value: server.isEnabled.map(booleanDescription))
                                            labeledField("Mode", value: server.serverMode)
                                            labeledField("Weight", value: server.weight.map { "\($0)%" })
                                        }
                                        .padding(.vertical, 4)
                                    }
                                } else {
                                    Text("No origin servers are listed for this data center.")
                                        .foregroundStyle(.secondary)
                                }
                            }
                        }
                    } else {
                        Section("Data Centers") {
                            Text("No data centers are configured.")
                                .foregroundStyle(.secondary)
                        }
                    }

                    if manager.dataCenterConfigurations.count > 1, index < manager.dataCenterConfigurations.count - 1 {
                        Section { EmptyView() }
                    }
                }
            }
            .listStyle(.insetGrouped)
            .refreshable {
                await manager.refreshDataCenters(siteID: site.siteID)
            }
        }
        .navigationBarBackButtonHidden(true)
        .task(id: manager.activeConnectionID) {
            manager.loadDataCentersIfNeeded(siteID: site.siteID)
        }
        .onDisappear {
            manager.endDataCenterView(siteID: site.siteID)
        }
        .alert("Editing Unavailable", isPresented: Binding(
            get: { editErrorMessage != nil },
            set: { if !$0 { editErrorMessage = nil } }
        )) {
            Button("OK", role: .cancel) { editErrorMessage = nil }
        } message: {
            Text(editErrorMessage ?? "")
        }
    }

    @ViewBuilder
    private func labeledField(_ title: String, value: String?) -> some View {
        if let value, !value.isEmpty {
            LabeledContent(title) {
                Text(value)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.trailing)
                    .textSelection(.enabled)
            }
        }
    }

    private func booleanDescription(_ value: Bool) -> String {
        value ? "Yes" : "No"
    }

    private func sanitizedURL(_ value: String?) -> String? {
        guard let value,
              var components = URLComponents(string: value),
              components.scheme != nil else { return nil }
        components.user = nil
        components.password = nil
        return components.string
    }

    private var editingUnavailableReason: String? {
        guard site.ownerAccountID != nil else {
            return "The site's owning account ID is unavailable; editing is disabled."
        }
        guard manager.hasLoadedDataCenters else {
            return "Wait for the configuration to load before editing."
        }
        return DataCenterEditEligibility.unsupportedReason(for: manager.dataCenterConfigurations)
    }
}
