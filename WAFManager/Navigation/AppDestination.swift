import Foundation

enum AppDestination: Hashable {
    case apiKeys
    case addAPIKey
    case manageAPIKey(UUID)
    case replaceAPIKey(UUID)
    case accounts
    case sites(accountID: String, accountName: String)
    case siteManagement(accountID: String, accountName: String, site: Site)
    case dataCenter(accountID: String, accountName: String, site: Site)
    case editDataCenter(accountID: String, accountName: String, site: Site, sessionID: UUID)
}

struct NavigationBreadcrumb: Identifiable, Hashable {
    let id = UUID()
    var title: String
    var destination: AppDestination?
}
