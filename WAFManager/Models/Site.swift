import Foundation

struct Site: Identifiable, Hashable {
    var id: String { siteID }
    let siteID: String
    let domainName: String
    let ownerAccountID: String?

    init(siteID: String, domainName: String, ownerAccountID: String? = nil) {
        self.siteID = siteID
        self.domainName = domainName
        self.ownerAccountID = ownerAccountID
    }

    func matchesSearch(_ searchText: String) -> Bool {
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else { return true }
        return domainName.localizedCaseInsensitiveContains(query)
            || siteID.localizedCaseInsensitiveContains(query)
    }

    static func sortedAlphabetically(_ sites: [Site]) -> [Site] {
        sites.sorted {
            let comparison = $0.domainName.localizedCaseInsensitiveCompare($1.domainName)
            if comparison == .orderedSame {
                return $0.siteID < $1.siteID
            }
            return comparison == .orderedAscending
        }
    }
}
