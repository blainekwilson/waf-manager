import SwiftUI

struct SitesView: View {
    @Bindable var manager: APIConnectionManager
    let accountID: String
    let accountName: String
    var onLeaveSitesFlow: () -> Void
    var onSelectDestination: (AppDestination) -> Void
    var onWAFManagerTap: () -> Void
    var onAPIKeysTap: () -> Void

    @State private var searchText = ""

    private var filteredSites: [Site] {
        manager.activeSites.filter { $0.matchesSearch(searchText) }
    }

    private var countDescription: String {
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        if query.isEmpty {
            return "\(manager.activeSites.count) sites"
        }
        return "\(filteredSites.count) of \(manager.activeSites.count) sites"
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            NavigationBanner(
                breadcrumbs: [
                    NavigationBreadcrumb(title: "WAF Manager", destination: .accounts),
                    NavigationBreadcrumb(title: manager.activeConnection?.name ?? "No Active Connection", destination: .accounts),
                    NavigationBreadcrumb(title: accountName, destination: nil)
                ],
                onSelectDestination: onSelectDestination,
                onWAFManagerTap: onWAFManagerTap,
                onAPIKeysTap: onAPIKeysTap
            )

            TextField("Search sites", text: $searchText)
                .textFieldStyle(.roundedBorder)
                .padding(.horizontal)
                .accessibilityIdentifier("sites.search")

            Text(countDescription)
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .padding(.horizontal)
                .accessibilityIdentifier("sites.count")

            List {
                if manager.isLoadingSites {
                    HStack(spacing: 10) {
                        ProgressView()
                        Text("Loading sites… \(manager.siteLoadProgress) retrieved")
                            .foregroundStyle(.secondary)
                    }
                    .accessibilityIdentifier("sites.loading")
                }

                if let info = manager.siteLoadInfoMessage {
                    Text(info)
                        .foregroundStyle(.orange)
                        .accessibilityIdentifier("sites.incomplete")
                }

                if let error = manager.siteLoadErrorMessage {
                    VStack(alignment: .leading, spacing: 8) {
                        Text(error)
                            .foregroundStyle(.red)
                        Button("Retry") {
                            manager.refreshSites(accountID: accountID)
                        }
                        .buttonStyle(.bordered)
                        .accessibilityIdentifier("sites.retry")
                    }
                }

                if manager.activeSites.isEmpty,
                   !manager.isLoadingSites,
                   manager.siteLoadErrorMessage == nil {
                    Text("No sites found for this account.")
                        .foregroundStyle(.secondary)
                        .accessibilityIdentifier("sites.empty")
                } else if filteredSites.isEmpty,
                          !manager.isLoadingSites,
                          manager.siteLoadErrorMessage == nil {
                    Text("No sites match your search.")
                        .foregroundStyle(.secondary)
                        .accessibilityIdentifier("sites.noSearchResults")
                }

                ForEach(filteredSites) { site in
                    NavigationLink(
                        value: AppDestination.siteManagement(
                            accountID: accountID,
                            accountName: accountName,
                            site: site
                        )
                    ) {
                        HStack {
                            VStack(alignment: .leading, spacing: 4) {
                                Text(site.domainName)
                                    .font(.body)
                                    .foregroundStyle(.primary)
                                Text("Site ID: \(site.siteID)")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                            Spacer(minLength: 12)
                            Image(systemName: "chevron.right")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(.tertiary)
                        }
                        .padding(.vertical, 3)
                    }
                    .buttonStyle(.plain)
                    .accessibilityElement(children: .combine)
                    .accessibilityIdentifier("sites.row.\(site.siteID)")
                }
            }
            .listStyle(.plain)
            .refreshable {
                manager.refreshSites(accountID: accountID)
            }
        }
        .navigationBarBackButtonHidden(true)
        .task {
            manager.loadSitesIfNeeded(accountID: accountID)
        }
        .onDisappear(perform: onLeaveSitesFlow)
        .onChange(of: manager.siteSessionToken) {
            searchText = ""
        }
    }
}
