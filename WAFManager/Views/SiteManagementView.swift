import SwiftUI

struct SiteManagementView: View {
    let site: Site
    let connectionName: String
    let accountID: String
    let accountName: String
    var onSelectDestination: (AppDestination) -> Void
    var onWAFManagerTap: () -> Void
    var onAPIKeysTap: () -> Void

    private enum ManagementOption: CaseIterable, Identifiable {
        case dataCenter

        var id: Self { self }

        var title: String { "Data Center" }
        var symbol: String { "server.rack" }
    }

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
                    NavigationBreadcrumb(title: site.domainName, destination: nil)
                ],
                onSelectDestination: onSelectDestination,
                onWAFManagerTap: onWAFManagerTap,
                onAPIKeysTap: onAPIKeysTap
            )

            VStack(alignment: .leading, spacing: 4) {
                Text(site.domainName)
                    .font(.title2.weight(.semibold))
                    .accessibilityIdentifier("siteManagement.name")
                Text("Site ID: \(site.siteID)")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .accessibilityIdentifier("siteManagement.siteID")
            }
            .padding(.horizontal)

            List {
                Section {
                    ForEach(ManagementOption.allCases) { option in
                        Button {
                            select(option)
                        } label: {
                            Label(option.title, systemImage: option.symbol)
                        }
                        .accessibilityIdentifier("siteManagement.\(option.title.replacingOccurrences(of: " ", with: ""))")
                    }
                }
            }
            .listStyle(.insetGrouped)
        }
        .navigationBarBackButtonHidden(true)
    }

    private func select(_ option: ManagementOption) {
        switch option {
        case .dataCenter:
            onSelectDestination(.dataCenter(accountID: accountID, accountName: accountName, site: site))
        }
    }
}
