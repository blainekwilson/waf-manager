# WAF Manager Architecture

See also: [`README.md`](../README.md), [`requirements.md`](requirements.md), [`roadmap.md`](roadmap.md)

## Application Architecture Overview

### Existing (0.1.0-alpha.2)

- Single-target SwiftUI iOS app.
- Navigation/UI remains SwiftUI-first with reusable banner and typed destinations.
- Business rules and connection lifecycle are centralized in `APIConnectionManager`.
- Connection metadata persistence uses UserDefaults.
- Credential persistence uses Keychain generic password items.
- Accounts/subaccounts are still mock data per connection.

### Planned (toward 0.1.0)

- Add Imperva API client layer with verified endpoint contracts.
- Add network loading/error state models for API-backed screens.
- Add request cancellation/discard flow for stale active-connection requests.

## Project Directory Structure

### Existing

- `WAFManager/Models`
  - `APIConnection.swift`
  - `Account.swift`
  - `ConnectionMetadata.swift`
- `WAFManager/Services`
  - `APIConnectionManager.swift`
  - `CredentialStorage.swift`
  - `ConnectionMetadataStore.swift`
  - `AppEnvironment.swift`
  - `InMemoryStores.swift`
  - `MockConnectionTester.swift`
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
- `WAFManagerTests`
  - `WAFManagerTests.swift`
- `WAFManagerUITests`
  - `WAFManagerUITests.swift`

### Planned additions

- Imperva API client and response mappers.
- Network request invalidation and response-gating utilities.

## SwiftUI Views and Reusable Components

### Existing

- `ContentView` initializes `APIConnectionManager` via `AppEnvironment`.
- `NavigationBanner` provides common top navigation + breadcrumb row.
- `APIKeysListView` renders connections with Accounts/Manage/Make Active actions.
- `AddAPIKeyView`, `ManageAPIKeyView`, `ReplaceAPIKeyView` handle credential workflows.
- `AccountsView` displays searchable parent/subaccount hierarchy via `DisclosureGroup`.

### Planned

- Dedicated loading/error view components for API-backed operations.

## Application State Management

### Existing

- `APIConnectionManager` is `@Observable` and `@MainActor`.
- Core state:
  - `connections: [APIConnection]`
  - `activeConnectionID: UUID?`
  - `accountSessionToken: UUID`
  - `startupErrorMessage: String?`
- On startup, manager loads metadata, checks credential availability, reconciles active selection, and persists active state.

### Planned

- Persist per-connection API-derived account caches with explicit invalidation strategy.

## Navigation Architecture

### Existing

- `NavigationStack(path:)` in `AppRootView`.
- Destinations represented by `AppDestination` enum.
- Banner actions route globally:
  - `WAF Manager` -> `.accounts` if usable active connection exists.
  - `WAF Manager` -> API key list when no usable active connection exists.
  - `API Keys` -> API key list root.

```mermaid
flowchart TD
    A[App Launch] --> B[ContentView]
    B --> C[AppRootView NavigationStack]
    C --> D[API Keys List]
    D -->|Add API Key| E[Add API Key]
    D -->|Manage| F[Manage API Key]
    D -->|Accounts| G[Accounts]
    D -->|Make Active| D
    F -->|Replace API Key| H[Replace API Key]
    F -->|Save/Delete| D
    H -->|Save/Cancel| F
    E -->|Save/Cancel| D
    C -->|WAF Manager (usable active)| G
    C -->|WAF Manager (no usable active)| D
    C -->|API Keys| D
```

## Data Models

### Existing

- `ConnectionMetadata`
  - `id: UUID`
  - `name: String`
  - Codable model saved in UserDefaults.
- `APICredentials`
  - `apiID: String`
  - `apiKey: String`
  - Stored in Keychain and redacted debug description.
- `APIConnection`
  - `id: UUID`
  - `name: String`
  - `apiID: String` (display value)
  - `credentialAvailability: CredentialAvailability`
  - `mockAccounts: [ParentAccount]`

### Planned

- Imperva API response DTOs and mappers.

## API Connection Management

### Existing

`APIConnectionManager` centralizes:

- Startup restoration/reconciliation.
- Add/update/delete connection workflows.
- API key replacement via secure update flow.
- Active selection rules and persistence.
- Credential availability checks and sanitized failures.
- Account session invalidation token updates.

### Planned

- Add request invalidation hooks for network-backed operations.
- Add API-specific retry and outcome verification policies.

## Credential Storage Architecture

### Existing

- `KeychainCredentialStore` implements `CredentialStoring`.
- Generic password items are keyed by:
  - `kSecAttrService = com.blainekwilson.WAFManager.credentials` (or test namespace)
  - `kSecAttrAccount = connection UUID`
- Accessibility is `kSecAttrAccessibleWhenUnlockedThisDeviceOnly`.
- Sync is disabled (`kSecAttrSynchronizable = false`).
- `UserDefaultsConnectionMetadataStore` stores:
  - connection metadata collection
  - active connection UUID

```mermaid
flowchart LR
    UI[Add/Manage/Replace Views] --> M[APIConnectionManager]
    M --> KC[(Keychain: API ID + API Key)]
    M --> UD[(UserDefaults: name + UUID + active UUID)]
    M --> MEM[(Observable UI State)]
```

### Planned

- Live credential validation against Imperva API during add/replace.

## Imperva API Client Architecture

### Existing

- No Imperva API communication in current source.
- Connection test actions display explicit alpha.3 informational messaging.
- Accounts are generated by `MockAccountFactory`.

### Planned

- Imperva-specific API client using `URLSession` and `Codable`.
- Authenticated connection validation.
- Account/subaccount discovery with pagination.
- HTTP + application-level error decoding.

## Connection Isolation

### Existing

- Active connection changes refresh `accountSessionToken`.
- `AccountsView` resets search + expand/collapse state when token changes.
- Replacing active credentials also invalidates account session state.

### Planned

- Cancel/discard stale in-flight network requests on active connection switch.
- Enforce per-connection API cache isolation.

## Error Handling

### Existing

- Storage/service errors are converted to sanitized user-facing messages.
- Missing/temporarily unavailable credentials are represented explicitly.
- No credential values are included in error text.

### Planned

- Structured transport/API error mapping once networking is introduced.

## Dependency Injection and Testing

### Existing

- Protocol-based storage boundaries:
  - `CredentialStoring`
  - `ConnectionMetadataStoring`
- In-memory store implementations support isolated unit tests.
- UI tests use suite-scoped launch environment isolation.

```mermaid
flowchart TD
    Root[ContentView/AppEnvironment] --> Manager[APIConnectionManager]
    Manager --> Meta[ConnectionMetadataStoring]
    Manager --> Cred[CredentialStoring]
    Tests[WAFManagerTests] --> InMemory[InMemory Stores]
    UITests[WAFManagerUITests] --> Env[Launch Environment Isolation]
```

## Security Boundaries

### Existing boundary

- Existing API keys are never rendered in SwiftUI fields.
- API key input uses `SecureField`.
- Credentials are persisted only in Keychain; metadata only in UserDefaults.
- Delete operation requires confirmation.

### Planned boundary

- Live transport security and API error-hardening for Imperva API client.

## Architecture Scope Note

This architecture is intentionally Imperva-specific. No provider abstraction layer is planned for 0.1.0.
