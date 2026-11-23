import SwiftUI

struct EditDataCenterView: View {
    @Bindable var manager: APIConnectionManager
    let session: DataCenterEditSession
    var onSelectDestination: (AppDestination) -> Void
    var onWAFManagerTap: () -> Void
    var onAPIKeysTap: () -> Void

    @State private var draft: DataCenterEditDraft?
    @State private var isSubmitting = false
    @State private var showUpdateConfirmation = false
    @State private var showDiscardConfirmation = false
    @State private var pendingDestination: AppDestination?
    @State private var pendingNavigation: NavigationAction?
    @State private var errorMessage: String?

    private enum NavigationAction {
        case wafManager
        case apiKeys
        case destination
    }

    init(
        manager: APIConnectionManager,
        session: DataCenterEditSession,
        onSelectDestination: @escaping (AppDestination) -> Void,
        onWAFManagerTap: @escaping () -> Void,
        onAPIKeysTap: @escaping () -> Void
    ) {
        self.manager = manager
        self.session = session
        self.onSelectDestination = onSelectDestination
        self.onWAFManagerTap = onWAFManagerTap
        self.onAPIKeysTap = onAPIKeysTap
        _draft = State(initialValue: try? DataCenterEditDraft(configuration: session.originalConfiguration))
    }

    private var hasUnsavedChanges: Bool {
        draft?.hasChanges(comparedTo: session.originalConfiguration) ?? false
    }

    private var validationMessage: String? {
        guard let draft else { return "This edit session is no longer available." }
        guard manager.isEditSessionCurrent(session) else {
            return "The connection or configuration changed. Return to Data Center and refresh before editing again."
        }
        return draft.validationError(for: session.originalConfiguration)
    }

    private var proposedRequest: ImpervaDataCentersUpdateRequest? {
        guard let draft else { return nil }
        return try? draft.updateRequest(preserving: session.originalConfiguration)
    }

    private var originalMode: String {
        session.originalConfiguration.first?.dataCenterMode ?? "Unknown"
    }

    private var originalAddresses: [String] {
        session.originalConfiguration.first?.dataCenters?.first?.servers?.compactMap(\.address) ?? []
    }

    var body: some View {
        Form {
            NavigationBanner(
                breadcrumbs: [
                    NavigationBreadcrumb(title: "WAF Manager", destination: .accounts),
                    NavigationBreadcrumb(title: session.connectionName, destination: .accounts),
                    NavigationBreadcrumb(
                        title: session.accountName,
                        destination: .sites(accountID: session.accountID, accountName: session.accountName)
                    ),
                    NavigationBreadcrumb(
                        title: session.siteName,
                        destination: .siteManagement(accountID: session.accountID, accountName: session.accountName, site: Site(siteID: session.siteID, domainName: session.siteName, ownerAccountID: session.ownerAccountID))
                    ),
                    NavigationBreadcrumb(
                        title: "Data Center",
                        destination: .dataCenter(accountID: session.accountID, accountName: session.accountName, site: Site(siteID: session.siteID, domainName: session.siteName, ownerAccountID: session.ownerAccountID))
                    ),
                    NavigationBreadcrumb(title: "Edit Data Center", destination: nil)
                ],
                onSelectDestination: requestNavigation(to:),
                onWAFManagerTap: { requestNavigation(action: .wafManager) },
                onAPIKeysTap: { requestNavigation(action: .apiKeys) },
                isInteractionDisabled: isSubmitting || manager.isUpdatingDataCenters
            )
            .listRowInsets(EdgeInsets())

            Section("Site") {
                LabeledContent("Site", value: session.siteName)
                    .accessibilityIdentifier("editDataCenter.siteName")
                LabeledContent("Site ID", value: session.siteID)
                    .accessibilityIdentifier("editDataCenter.siteID")
            }

            Section("Edit Data Center") {
                if let draft {
                    Picker("Data Center Mode", selection: modeBinding(for: draft)) {
                        ForEach(EditableDataCenterMode.allCases) { mode in
                            Text(mode.title).tag(mode)
                        }
                    }
                    .accessibilityIdentifier("editDataCenter.mode")

                    originServerFields(index: 0, draft: draft)

                    if draft.isOriginServerTwoVisible {
                        originServerFields(index: 1, draft: draft)
                        Button("Remove Origin Server 2", role: .destructive) {
                            updateDraft { $0.removeSecondOriginServer() }
                        }
                        .accessibilityIdentifier("editDataCenter.removeOrigin2")
                    } else if draft.mode == .singleDataCenter {
                        Button("Add Origin Server") {
                            do {
                                guard var updated = self.draft else { return }
                                try updated.addSecondOriginServer(for: session.originalConfiguration)
                                self.draft = updated
                            } catch {
                                errorMessage = error.localizedDescription
                            }
                        }
                        .accessibilityIdentifier("editDataCenter.addOrigin2")
                    }
                } else {
                    Text("This configuration cannot be represented safely for editing.")
                        .foregroundStyle(.secondary)
                }
            }

            if let validationMessage {
                Section {
                    Label(validationMessage, systemImage: "exclamationmark.triangle")
                        .foregroundStyle(.orange)
                        .accessibilityIdentifier("editDataCenter.validation")
                }
            }

            if let errorMessage {
                Section {
                    Text(errorMessage)
                        .foregroundStyle(.red)
                        .accessibilityIdentifier("editDataCenter.error")
                }
            }

            Section {
                Button("Update") {
                    showUpdateConfirmation = true
                }
                .disabled(isSubmitting || manager.isUpdatingDataCenters || !hasUnsavedChanges || validationMessage != nil || proposedRequest == nil)
                .accessibilityIdentifier("editDataCenter.update")

                Button("Cancel", role: .cancel) {
                    requestNavigation(to: .dataCenter(
                        accountID: session.accountID,
                        accountName: session.accountName,
                        site: Site(siteID: session.siteID, domainName: session.siteName, ownerAccountID: session.ownerAccountID)
                    ))
                }
                .disabled(isSubmitting || manager.isUpdatingDataCenters)
                .accessibilityIdentifier("editDataCenter.cancel")
            }
        }
        .navigationBarBackButtonHidden(true)
        .interactiveDismissDisabled(hasUnsavedChanges || isSubmitting || manager.isUpdatingDataCenters)
        .confirmationDialog("Review Data Center Update", isPresented: $showUpdateConfirmation, titleVisibility: .visible) {
            Button("Confirm Update", role: .destructive) {
                Task { await submitUpdate() }
            }
            .accessibilityIdentifier("editDataCenter.confirmUpdate")
            Button("Cancel", role: .cancel) {}
        } message: {
            Text(reviewSummary)
        }
        .confirmationDialog("Discard Unsaved Changes?", isPresented: $showDiscardConfirmation, titleVisibility: .visible) {
            Button("Discard Changes", role: .destructive) {
                discardAndNavigate()
            }
            Button("Keep Editing", role: .cancel) {
                pendingDestination = nil
                pendingNavigation = nil
            }
        } message: {
            Text("Your origin server changes have not been submitted.")
        }
        .alert("Data Center Update", isPresented: Binding(
            get: { errorMessage != nil },
            set: { if !$0 { errorMessage = nil } }
        )) {
            Button("OK", role: .cancel) { errorMessage = nil }
        } message: {
            Text(errorMessage ?? "")
        }
        .onChange(of: manager.activeConnectionID) { _, newID in
            if newID != session.connectionID {
                errorMessage = DataCenterEditError.connectionChanged.localizedDescription
            }
        }
    }

    private var reviewSummary: String {
        guard let draft, let proposedRequest,
              let proposed = proposedRequest.data.first,
              let proposedServers = proposed.dataCenters?.first?.servers else { return "The proposed configuration cannot be serialized safely." }
        var lines = [
            "Site: \(session.siteName) (ID \(session.siteID))",
            "Active connection: \(session.connectionName)",
            "Owning account: \(session.ownerAccountName) (ID \(session.ownerAccountID))"
        ]
        if originalMode != draft.mode.rawValue {
            lines.append("Data Center mode: \(originalMode) → \(draft.mode.rawValue)")
        }
        for (index, address) in originalAddresses.enumerated() {
            let newAddress = proposedServers.indices.contains(index) ? proposedServers[index].address : nil
            if newAddress == nil {
                lines.append("Origin Server \(index + 1) will be removed: \(address)")
            } else if let newAddress, newAddress != address {
                lines.append("Origin Server \(index + 1): \(address) → \(newAddress)")
            }
        }
        if proposedServers.count > originalAddresses.count {
            for index in originalAddresses.count..<proposedServers.count {
                lines.append("Origin Server \(index + 1) will be added: \(proposedServers[index].address)")
            }
        }
        return lines.joined(separator: "\n")
    }

    @ViewBuilder
    private func originServerFields(index: Int, draft: DataCenterEditDraft) -> some View {
        if draft.originServers.indices.contains(index) {
            let server = draft.originServers[index]
            Section("Origin Server \(index + 1)") {
                if let serverID = server.serverID {
                    LabeledContent("Server ID", value: String(serverID))
                        .foregroundStyle(.secondary)
                } else {
                    Text("New origin server; Imperva will assign its ID.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
                TextField("IP Address / CNAME", text: addressBinding(for: server.id))
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .accessibilityIdentifier("editDataCenter.originAddress.\(index + 1)")
            }
        }
    }

    private func modeBinding(for currentDraft: DataCenterEditDraft) -> Binding<EditableDataCenterMode> {
        Binding(
            get: { draft?.mode ?? currentDraft.mode },
            set: { newMode in updateDraft { $0.mode = newMode } }
        )
    }

    private func addressBinding(for id: UUID) -> Binding<String> {
        Binding(
            get: { draft?.originServers.first(where: { $0.id == id })?.address ?? "" },
            set: { newAddress in
                updateDraft { draft in
                    guard let index = draft.originServers.firstIndex(where: { $0.id == id }) else { return }
                    draft.originServers[index].address = newAddress
                }
            }
        )
    }

    private func updateDraft(_ update: (inout DataCenterEditDraft) -> Void) {
        guard var current = draft else { return }
        update(&current)
        draft = current
    }

    private func requestNavigation(to destination: AppDestination) {
        pendingDestination = destination
        pendingNavigation = .destination
        if hasUnsavedChanges {
            showDiscardConfirmation = true
        } else {
            discardAndNavigate()
        }
    }

    private func requestNavigation(action: NavigationAction) {
        pendingDestination = nil
        pendingNavigation = action
        if hasUnsavedChanges {
            showDiscardConfirmation = true
        } else {
            discardAndNavigate()
        }
    }

    private func discardAndNavigate() {
        manager.cancelDataCenterEditSession(id: session.id)
        switch pendingNavigation {
        case .wafManager:
            onWAFManagerTap()
        case .apiKeys:
            onAPIKeysTap()
        case .destination:
            if let pendingDestination { onSelectDestination(pendingDestination) }
        case nil:
            onSelectDestination(.dataCenter(
                accountID: session.accountID,
                accountName: session.accountName,
                site: Site(siteID: session.siteID, domainName: session.siteName, ownerAccountID: session.ownerAccountID)
            ))
        }
        pendingDestination = nil
        pendingNavigation = nil
    }

    @MainActor
    private func submitUpdate() async {
        guard let draft,
              manager.isEditSessionCurrent(session) else {
            errorMessage = DataCenterEditError.sessionExpired.localizedDescription
            return
        }
        isSubmitting = true
        errorMessage = nil
        let result = await manager.updateDataCenters(sessionID: session.id, draft: draft)
        isSubmitting = false
        switch result {
        case .success:
            manager.cancelDataCenterEditSession(id: session.id)
            onSelectDestination(.dataCenter(
                accountID: session.accountID,
                accountName: session.accountName,
                site: Site(siteID: session.siteID, domainName: session.siteName, ownerAccountID: session.ownerAccountID)
            ))
        case .failure(let error):
            errorMessage = error.localizedDescription
        }
    }
}
