import SwiftUI

struct NavigationBanner: View {
    var breadcrumbs: [NavigationBreadcrumb]
    var onSelectDestination: (AppDestination) -> Void
    var onWAFManagerTap: () -> Void
    var onAPIKeysTap: () -> Void
    var isInteractionDisabled = false

    private var visibleBreadcrumbs: [NavigationBreadcrumb] {
        breadcrumbs.filter { $0.title != "WAF Manager" }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Button("WAF Manager", action: onWAFManagerTap)
                    .font(.headline)
                    .accessibilityIdentifier("nav.wafManager")
                    .disabled(isInteractionDisabled)

                Spacer()

                Button("API Keys", action: onAPIKeysTap)
                    .font(.headline)
                    .accessibilityIdentifier("nav.apiKeys")
                    .disabled(isInteractionDisabled)
            }

            if !visibleBreadcrumbs.isEmpty {
                ScrollViewReader { proxy in
                    ScrollView(.horizontal) {
                        HStack(spacing: 6) {
                            ForEach(Array(visibleBreadcrumbs.enumerated()), id: \.element.id) { index, breadcrumb in
                                Group {
                                    if let destination = breadcrumb.destination {
                                        Button(breadcrumb.title) {
                                            onSelectDestination(destination)
                                        }
                                        .disabled(isInteractionDisabled)
                                    } else {
                                        Text(breadcrumb.title)
                                            .foregroundStyle(.secondary)
                                    }
                                }
                                .lineLimit(1)
                                .fixedSize(horizontal: true, vertical: false)
                                .id(breadcrumb.id)

                                if index < visibleBreadcrumbs.count - 1 {
                                    Image(systemName: "chevron.right")
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                        .fixedSize()
                                }
                            }
                        }
                    }
                    .scrollIndicators(.hidden)
                    .onAppear {
                        if let currentID = visibleBreadcrumbs.last?.id {
                            proxy.scrollTo(currentID, anchor: .trailing)
                        }
                    }
                    .onChange(of: visibleBreadcrumbs.last?.id) { _, currentID in
                        if let currentID {
                            withAnimation {
                                proxy.scrollTo(currentID, anchor: .trailing)
                            }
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
