# WAF Manager Architecture

See also: [README.md](../README.md), [requirements.md](requirements.md), [imperva-api-reference.md](imperva-api-reference.md), and [roadmap.md](roadmap.md).

**Implementation baseline:** November 29, 2026 source archive; target v1.0.0. This is a description of reviewed source, not a claim that this documentation pass executed an Xcode build.

## Overview

WAF Manager is a single-target SwiftUI iOS application for Imperva Cloud WAF. The UI uses typed navigation and a shared banner; `APIConnectionManager` owns observable application state and coordinates persistence, discovery, editing and request lifecycle. No separate backend or multi-vendor WAF abstraction is included.

Implemented workflows include:

- Manage named Keychain-backed API connections and an active connection selection.
- Discover and search accounts/subaccounts and paginated sites.
- Open Site Management and inspect Data Center configurations via v3 GET.
- Edit narrowly supported one-Data-Center configurations via a dedicated origin editor and v3 PUT, followed by read-back verification.

## Project structure

The relevant files in the uploaded project include:

| Location | Responsibility |
|---|---|
| `WAFManager/Navigation/AppRootView.swift`, `AppDestination.swift` | Root `NavigationStack` and typed destinations |
| `WAFManager/Components/NavigationBanner.swift` | Shared navigation actions and breadcrumbs |
| `WAFManager/Views/APIKeysListView.swift`, `AddAPIKeyView.swift`, `ManageAPIKeyView.swift`, `ReplaceAPIKeyView.swift` | API connection UI |
| `WAFManager/Views/AccountsView.swift`, `SitesView.swift`, `SiteManagementView.swift` | Account/site browsing |
| `WAFManager/Views/DataCenterView.swift`, `EditDataCenterView.swift` | Read-only and editable Data Center interfaces |
| `WAFManager/Services/APIConnectionManager.swift` | `@MainActor` observable application coordination and state |
| `WAFManager/Services/CredentialStorage.swift`, `ConnectionMetadataStore.swift` | Keychain and UserDefaults persistence |
| `WAFManager/Services/ImpervaClient.swift` | Live/fixture client, HTTP construction, decoding and API operations |
| `WAFManager/Services/AccountsAPIService.swift`, `SitesAPIService.swift`, `DataCentersAPIService.swift` | API service adapters |
| `WAFManager/Models/ImpervaAPIModels.swift`, `ImpervaJSONValue.swift` | Response models and preservation of additional JSON properties |
| `WAFManager/Models/OriginServerEditor.swift`, `ImpervaDataCentersUpdateModels.swift` | Editing state, eligibility, validation, PUT DTO and verification |
| `WAFManagerTests/OriginServerEditorTests.swift`, `ImpervaClientTests.swift`, `WAFManagerTests.swift`; `WAFManagerUITests/` | Automated test source |

## Navigation

```mermaid
flowchart TD
    A[App Launch] --> B[AppRootView / NavigationStack]
    B --> C[API Keys]
    B --> D[Accounts]
    C --> E[Add / Manage / Replace credentials]
    C -->|Accounts on selected connection| D
    D -->|Choose account or subaccount| F[Sites]
    F -->|Choose site| G[Site Management]
    G -->|Data Center| H[Data Center - read-only]
    H -->|Eligible configuration / Edit| I[Edit Data Center]
    I -->|Cancel| H
    I -->|Confirm and update / verify| H
    B -->|WAF Manager| D
    B -->|API Keys| C
```

- The shared navigation banner provides `WAF Manager`, `API Keys`, and applicable breadcrumbs.
- Sites data is retained in memory while navigating deeper into a site, subject to cache invalidation/refresh behavior.
- The read-only Data Center screen can display more layouts than the editor supports.
- Edit navigation is disabled or explained when editing cannot safely represent the returned configuration.

## Application state and services

`APIConnectionManager` is an observable, main-actor coordinator. The source implements:

- Startup restoration of connection metadata and active selection.
- Credential creation, update, replacement, deletion and validation.
- Account/subaccount discovery, error and loading state.
- Account-scoped site retrieval, pagination progress, search-view cache support and error/partial states.
- Site-scoped Data Center GET, in-memory configuration and loading/error state.
- Data Center edit sessions, active-update flag, preflight GET, PUT invocation and read-back comparison.
- Stale-response rejection using current connection, credential generation and relevant site/request identities.

`AccountsAPIService`, `SitesAPIService`, and `DataCentersAPIService` delegate HTTP operations to the shared `ImpervaClient` interface. The live implementation uses `URLSession` and separate v1 and v3 decoding conventions. Fixtures and in-memory stores support tests/previews.

## Credential and metadata storage

```mermaid
flowchart LR
    UI[SwiftUI Views] --> M[APIConnectionManager]
    M --> K[(iOS Keychain: API ID + API Key)]
    M --> U[(UserDefaults: names, UUIDs, active UUID)]
    M --> A[AccountsAPIService]
    M --> S[SitesAPIService]
    M --> D[DataCentersAPIService]
    A --> C[LiveImpervaClient]
    S --> C
    D --> C
```

- Credentials use generic-password Keychain entries keyed to stable connection UUIDs, with `kSecAttrAccessibleWhenUnlockedThisDeviceOnly` accessibility.
- Non-sensitive connection metadata and active-connection UUID use UserDefaults.
- Saved keys are not displayed in the views; a visibility toggle applies to newly entered or replacement values.
- Network communication uses an ephemeral URL session and redirect protections in the client implementation.

## Data Center read and edit models

The v3 GET is decoded into `ImpervaDataCentersConfiguration`, its Data Center records, and associated origin server records. The existing read-only view displays these without exposing the stored kickstart password value.

Editing uses a separate sequence:

1. `DataCenterEditEligibility` rejects unsupported layouts. Editable input must contain **one configuration, exactly one Data Center**, a recognized `SINGLE_SERVER` or `SINGLE_DC` mode, valid identities and one or two compatible origins.
2. `DataCenterEditSession` captures connection UUID, credential generation, selected/owning account identity, site identity, and the original returned configuration.
3. `DataCenterEditDraft` holds the chosen mode and up to two origin drafts, including retained IDs and non-editable origin fields.
4. Validation checks address format and uniqueness, existing IP mode, applicable active/standby arrangements, minimum available server requirements, and weighted origins where relevant.
5. `ImpervaDataCentersUpdateRequest` uses dedicated `Encodable` update types (`ImpervaDataCentersUpdateModels.swift`) rather than blindly encoding the GET model. Known non-edited fields and captured additional JSON properties are carried forward as supported by the model.
6. `DataCenterUpdateVerifier` compares proposed versus read-back configuration, including non-edited fields and origin addresses; existing IDs are compared where present in the proposal.

The editor does **not** support arbitrary complex origin policies: configurations that cannot be safely represented remain read-only. The mode `SINGLE_SERVER`/`SINGLE_DC` is distinct from the Data Center's `ipMode` (`SINGLE_IP`/`MULTIPLE_IP`).

## Configuration-changing request lifecycle

```mermaid
flowchart TD
    A[Open Edit Data Center] --> B[Validate draft / supported layout]
    B --> C[Show confirmation of proposed changes]
    C --> D[Re-fetch current configuration]
    D --> E{Same as edit-session snapshot?}
    E -->|No| F[Reject overwrite and require refresh]
    E -->|Yes| G[Submit one v3 PUT]
    G --> H{Outcome known?}
    H -->|Successful response| I[GET configuration again]
    H -->|Unknown / timeout| I
    H -->|Rejected| J[Show sanitized error]
    I --> K{Read-back matches proposal?}
    K -->|Yes| L[Update cached configuration and return to read-only view]
    K -->|No or GET failed| M[Report unverified outcome; no automatic PUT retry]
```

The manager rejects stale edit sessions and blocks overlapping Data Center update submissions. Before the write, it fetches current settings and compares them to the original snapshot. If a change is detected, the write is declined. After PUT, it reads configuration again; uncertain outcomes are read back rather than automatically retried.

**Limit:** A preflight comparison is not an atomic compare-and-swap. Another administrator could change settings between the GET and PUT; no API-level conditional update is implemented in the inspected code.

## Error handling and security boundaries

- Imperva v1 operations check transport/HTTP status and application-level result codes. V3 operations use their own response/error paths.
- Client errors are categorized and sanitized for display.
- Authenticated HTTP requests are limited to the configured Imperva host, with TLS and redirect protections.
- The dedicated PUT path distinguishes rejected responses from outcomes where a change may have been applied despite a timeout/cancellation/response failure.
- Active connection changes and credential replacement invalidate stale data and edit-session identity.
- API requests should be performed with least-privileged credentials authorized for the intended operation.
- Successful live use of selected origin changes has been reported; a full Xcode test run, concurrency audit, and exhaustive tenant/API compatibility review were not performed as part of this documentation update.
