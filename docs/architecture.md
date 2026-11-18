# WAF Manager Architecture

See also: [`README.md`](../README.md), [`requirements.md`](requirements.md), [`roadmap.md`](roadmap.md)

## Application Architecture Overview

### Existing (0.1.0-alpha.3)

- Single-target SwiftUI iOS app.
- UI navigation and business logic are separated.
- `APIConnectionManager` centralizes connection lifecycle, active selection, validation, and account loading.
- Imperva API communication is centralized in `LiveImpervaClient` and wrapped by `AccountsAPIService`.
- Credential storage remains in Keychain; connection metadata remains in UserDefaults.

### Planned (before 0.1.0)

- Additional hardening for partial-result UX and broader retry diagnostics.
- Expanded edge-case integration coverage.

## Project Structure

- `WAFManager/Models`
  - `APIConnection.swift`
  - `Account.swift`
  - `ConnectionMetadata.swift`
  - `ImpervaAPIModels.swift`
- `WAFManager/Services`
  - `APIConnectionManager.swift`
  - `CredentialStorage.swift`
  - `ConnectionMetadataStore.swift`
  - `ImpervaClient.swift`
  - `AccountsAPIService.swift`
  - `AppEnvironment.swift`
  - `InMemoryStores.swift`
- `WAFManager/Components`
  - `NavigationBanner.swift`
- `WAFManager/Navigation`
  - `AppRootView.swift`
  - `AppDestination.swift`
- `WAFManager/Views`
  - `APIKeysListView.swift`
  - `AddAPIKeyView.swift`
  - `ManageAPIKeyView.swift`
  - `ReplaceAPIKeyView.swift`
  - `AccountsView.swift`

## Navigation

```mermaid
flowchart TD
    A[App Launch] --> B[ContentView]
    B --> C[AppRootView NavigationStack]
    C --> D[API Keys List]
    D -->|Add API Key| E[Add API Key]
    D -->|Manage| F[Manage API Key]
    D -->|Accounts| G[Accounts]
    F -->|Replace API Key| H[Replace API Key]
    E -->|Save/Cancel| D
    F -->|Save/Delete| D
    H -->|Save/Cancel| F
    C -->|WAF Manager| G
    C -->|API Keys| D
```

## State Management

`APIConnectionManager` (`@Observable`, `@MainActor`) owns:

- `connections`
- `activeConnectionID`
- `accountSessionToken`
- account loading/error/partial state
- startup and operation-level sanitized errors

Core responsibilities:

- startup restoration and reconciliation
- active connection rules
- credential add/update/replace/delete workflows
- live connection validation hooks
- account refresh and stale-response rejection

## Imperva API Integration

`LiveImpervaClient` responsibilities:

- build authenticated requests to `https://my.imperva.com`
- enforce HTTPS and expected host
- block redirects
- decode success and application-level error envelopes
- map HTTP, transport, timeout, TLS, rate-limit, and cancellation failures
- paginate `/accounts/list` and `/accounts/listSubAccounts`

`AccountsAPIService` transforms API discovery output into UI hierarchy models.

## Credential and Metadata Storage

```mermaid
flowchart LR
    UI[Views] --> M[APIConnectionManager]
    M --> K[(Keychain API ID + API Key)]
    M --> U[(UserDefaults metadata + active UUID)]
    M --> A[AccountsAPIService]
    A --> C[LiveImpervaClient]
```

- Keychain uses generic password entries keyed by connection UUID.
- UserDefaults stores only non-sensitive metadata and active connection ID.
- Views never access Keychain/UserDefaults directly.

## Connection Isolation

- Active connection changes invalidate account session token.
- Manager clears previous account data immediately.
- Async results are checked before applying to prevent stale response overwrite.
- Credentials for inactive test operations do not alter active connection state.

## Error Handling and Security Boundaries

- Errors are categorized (`ImpervaError`, connection manager errors) and sanitized for UI.
- No API key values are surfaced in UI errors or diagnostics.
- Existing API keys are never rendered back into visible fields.
- App remains Imperva-specific by design; no multi-provider abstraction is introduced.
