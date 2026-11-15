import SwiftUI

struct NavigationBanner: View {
    var breadcrumbs: [NavigationBreadcrumb]
    var onSelectDestination: (AppDestination) -> Void
    var onWAFManagerTap: () -> Void
    var onAPIKeysTap: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Button("WAF Manager", action: onWAFManagerTap)
                    .font(.headline)
                    .accessibilityIdentifier("nav.wafManager")

                Spacer()

                Button("API Keys", action: onAPIKeysTap)
                    .font(.headline)
                    .accessibilityIdentifier("nav.apiKeys")
            }

            if !breadcrumbs.isEmpty {
                HStack(spacing: 6) {
                    ForEach(Array(breadcrumbs.enumerated()), id: \.element.id) { index, breadcrumb in
                        if let destination = breadcrumb.destination {
                            Button(breadcrumb.title) {
                                onSelectDestination(destination)
                            }
                        } else {
                            Text(breadcrumb.title)
                                .foregroundStyle(.secondary)
                        }

                        if index < breadcrumbs.count - 1 {
                            Image(systemName: "chevron.right")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                }
                .font(.subheadline)
            }
        }
        .padding()
        .background(Color(.secondarySystemBackground))
        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
        .accessibilityElement(children: .contain)
    }
}
