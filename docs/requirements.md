# WAF Manager Requirements

Status labels:

- **Implemented (0.1.0-alpha.2)**: present in the current source code and tests.
- **Planned (target 0.1.0+)**: required but not yet implemented.
- **Partial**: implemented for mock/local behavior with live Imperva behavior planned.

## 1. Application scope

1. **APP-001** - The application shall support **Imperva Cloud WAF only** and shall not include multi-provider abstractions. **[Implemented]**
2. **APP-002** - Version 0.1.0 shall exclude site and origin management functionality. **[Implemented]**
3. **APP-003** - The app shall remain focused on API connection management and account/subaccount browsing for 0.1.0. **[Implemented]**

## 2. Common navigation

1. **NAV-001** - Every primary screen shall display a common navigation banner. **[Implemented]**
2. **NAV-002** - The banner shall display `WAF Manager` on the top left. **[Implemented]**
3. **NAV-003** - The banner shall display `API Keys` on the top right. **[Implemented]**
4. **NAV-004** - `WAF Manager` shall navigate to active connection accounts, or to API Keys when no active connection exists. **[Implemented]**
5. **NAV-005** - `API Keys` shall navigate to API key management list. **[Implemented]**
6. **NAV-006** - Breadcrumbs shall be shown where applicable and clickable when a destination exists. **[Implemented]**

## 3. API key listing

1. **KEY-001** - The API Keys list shall display each connection name and visible API ID. **[Implemented]**
2. **KEY-002** - The API Keys list shall indicate which connection is active. **[Implemented]**
3. **KEY-003** - Each connection row shall provide `Accounts` and `Manage` actions. **[Implemented]**
4. **KEY-004** - Each inactive connection row shall provide a `Make Active` action. **[Implemented]**
5. **KEY-005** - The list shall provide an `Add API Key` action. **[Implemented]**

## 4. Adding API keys

1. **KEY-006** - Add API Key shall provide fields for Name, API ID, and API Key. **[Implemented]**
2. **KEY-007** - API Key entry shall use `SecureField`. **[Implemented]**
3. **KEY-008** - Add API Key shall provide `Save`, `Cancel`, and `Test Connection` actions. **[Implemented]**
4. **KEY-009** - When the first connection is added, it shall become active automatically. **[Implemented]**

## 5. Managing API keys

1. **KEY-010** - Manage API Key shall allow editing Name and API ID. **[Implemented]**
2. **KEY-011** - Manage API Key shall not display an existing API key value (including masked or pre-filled values). **[Implemented]**
3. **KEY-012** - Manage API Key shall display credential status. **[Implemented]**
4. **KEY-013** - Manage API Key shall provide `Replace API Key`, `Test Connection`, `Save`, and `Delete API Key` actions. **[Implemented]**
5. **KEY-014** - Manage API Key shall provide `Make Active` for inactive connections. **[Implemented]**
6. **KEY-015** - Manage API Key shall indicate active status where applicable. **[Implemented]**

## 6. Replacing API keys

1. **KEY-016** - API key replacement shall be a dedicated explicit workflow. **[Implemented]**
2. **KEY-017** - Replace API Key shall show connection name and API ID and an empty secure API key input. **[Implemented]**
3. **KEY-018** - Replace API Key shall provide `Test Connection`, `Save`, and `Cancel` actions. **[Implemented]**
4. **KEY-019** - Replacement credentials shall be validated before overwriting existing credentials. **[Implemented (local validation + secure update); Planned (live validation)]**

## 7. Deleting API keys

1. **KEY-020** - Delete API Key shall require explicit confirmation before deletion. **[Implemented]**

## 8. Testing connections

1. **KEY-021** - Add, Manage, and Replace workflows shall support testing connection credentials. **[Implemented (informational alpha.3 message)]**
2. **KEY-022** - Connection testing shall not change active connection selection. **[Implemented]**
3. **API-001** - Connection testing shall validate against documented Imperva endpoints and auth requirements. **[Planned]**

## 9. Active connection management

1. **CON-001** - Exactly zero or one active connection shall exist at any time. **[Implemented]**
2. **CON-002** - Selecting `Accounts` for a connection shall activate that connection and navigate to its accounts. **[Implemented]**
3. **CON-003** - Selecting `Manage` for a connection shall not activate that connection. **[Implemented]**
4. **CON-004** - Selecting `Make Active` shall activate connection without navigation. **[Implemented]**
5. **CON-005** - If exactly one connection exists, it shall be active automatically. **[Implemented]**
6. **CON-006** - Adding additional connections shall preserve the current active connection. **[Implemented]**
7. **CON-007** - Deleting active connection with one remaining shall activate remaining connection. **[Implemented]**
8. **CON-008** - Deleting active connection with multiple remaining shall clear active selection. **[Implemented]**
9. **CON-009** - Deleting the final connection shall clear active selection. **[Implemented]**
10. **CON-010** - Switching active connection shall invalidate account navigation/data from previous connection. **[Implemented (UI/state token)]**
11. **CON-011** - Connection names, UUIDs, and active connection UUID shall be stored in UserDefaults. **[Implemented]**

## 10. Credential storage

1. **SEC-001** - API IDs and API keys shall be stored in iOS Keychain. **[Implemented]**
2. **SEC-002** - Existing API keys shall never be displayed in UI. **[Implemented]**

## 11. Account and subaccount listing

1. **ACT-001** - Accounts screen shall display the active connection name in breadcrumbs. **[Implemented]**
2. **ACT-002** - Parent account and subaccount names and account IDs shall be displayed. **[Implemented (mock data)]**
3. **ACT-003** - Parent accounts shall support expand/collapse behavior. **[Implemented]**
4. **ACT-004** - Accounts screen shall support searching parent/subaccount names and IDs. **[Implemented]**
5. **ACT-005** - Account data shall be sourced per active connection. **[Implemented (mock per-connection data)]**

## 12. Imperva API communication

1. **API-002** - API communication shall use documented Imperva Cloud WAF endpoints only. **[Planned]**
2. **API-003** - Account and subaccount discovery shall use live Imperva data instead of mocks. **[Planned]**
3. **API-004** - API pagination shall be implemented for list endpoints. **[Planned]**
4. **API-005** - HTTP and Imperva application-level API errors shall be surfaced with safe messaging. **[Planned]**
5. **API-006** - API rate limits shall be respected. **[Planned]**

## 13. Security requirements

1. **SEC-003** - Keychain items shall use `kSecAttrAccessibleWhenUnlockedThisDeviceOnly`. **[Implemented]**
2. **SEC-004** - Sensitive values shall not be logged or surfaced in error messages. **[Implemented (current storage/service errors are sanitized)]**
3. **SEC-005** - API transport shall require HTTPS and standard certificate validation. **[Planned]**
4. **SEC-006** - Data from one connection shall not appear under another connection context. **[Implemented (UI/session reset); Planned (network-layer enforcement)]**

## 14. Error handling

1. **APP-004** - Screens shall provide loading/empty/error-capable UI states appropriate to current data mode. **[Implemented (empty + sanitized local failures)]**
2. **API-007** - Network and API failures shall map to explicit, non-sensitive user-facing messages. **[Planned]**

## 15. Accessibility

1. **NAV-007** - Navigation controls shall use standard SwiftUI controls and support Dynamic Type/accessibility defaults. **[Implemented]**
2. **APP-005** - Future accessibility validation shall include VoiceOver and large text acceptance checks. **[Planned]**

## 16. Testing and acceptance criteria

1. **TST-001** - Unit tests shall verify active connection state transition rules. **[Implemented]**
2. **TST-002** - Unit tests shall verify switching active connections invalidates prior account session state. **[Implemented]**
3. **TST-003** - Credential persistence and replacement tests shall be added when Keychain/UserDefaults integration lands. **[Implemented]**
4. **TST-004** - API pagination and error-path tests shall be added with Imperva API client implementation. **[Planned]**
5. **TST-005** - UI tests shall validate navigation banner, breadcrumbs, and key management workflows before 0.1.0 release. **[Implemented (alpha.2 baseline set)]**
