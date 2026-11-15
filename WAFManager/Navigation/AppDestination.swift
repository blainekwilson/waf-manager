import Foundation

enum AppDestination: Hashable {
    case apiKeys
    case addAPIKey
    case manageAPIKey(UUID)
    case replaceAPIKey(UUID)
    case accounts
}

struct NavigationBreadcrumb: Identifiable, Hashable {
    let id = UUID()
    var title: String
    var destination: AppDestination?
}
