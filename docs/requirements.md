# WAF Manager Requirements

Status labels:

- **Implemented (0.2.0)**: present in source code and tests.
- **Partial**: implemented for baseline scenarios; additional edge-case hardening planned.
- **Planned**: required but not yet implemented.

## 1. Application scope

1. **APP-001** - Imperva Cloud WAF only. **[Implemented]**
2. **APP-002** - 0.2.0 includes site discovery and read-only Data Center configuration viewing; configuration changes and origin management are excluded. **[Implemented]**
3. **APP-003** - Focus on API connection management and account/subaccount/site browsing. **[Implemented]**

## 2. Common navigation

1. **NAV-001** - Common navigation banner. **[Implemented]**
2. **NAV-002** - `WAF Manager` top-left action. **[Implemented]**
3. **NAV-003** - `API Keys` top-right action. **[Implemented]**
4. **NAV-004** - `WAF Manager` routes to active accounts or API keys when none active. **[Implemented]**
5. **NAV-005** - `API Keys` routes to key management list. **[Implemented]**
6. **NAV-006** - Breadcrumbs are shown and clickable where applicable. **[Implemented]**

## 3. API key workflows

1. **KEY-001** - List shows connection name and API ID. **[Implemented]**
2. **KEY-002** - List indicates active connection. **[Implemented]**
3. **KEY-003** - List includes `Accounts` and `Manage`. **[Implemented]**
4. **KEY-004** - Inactive rows include `Make Active`. **[Implemented]**
5. **KEY-005** - Add API key action is available. **[Implemented]**
6. **KEY-006..KEY-020** - Add/manage/replace/delete workflows and confirmation constraints. **[Implemented]**
7. **KEY-021** - Add/manage/replace support live `Test Connection`. **[Implemented]**
8. **KEY-022** - Testing does not activate connections. **[Implemented]**

## 4. Active connection management

1. **CON-001..CON-009** - one-active-or-none rules and deletion transitions. **[Implemented]**
2. **CON-010** - active connection changes invalidate account state. **[Implemented]**
3. **CON-011** - metadata + active connection persistence in UserDefaults. **[Implemented]**

## 5. Credential storage and security

1. **SEC-001** - API ID and API key stored in Keychain. **[Implemented]**
2. **SEC-002** - existing API keys are not displayed. **[Implemented]**
3. **SEC-003** - `kSecAttrAccessibleWhenUnlockedThisDeviceOnly` for keychain items. **[Implemented]**
4. **SEC-004** - sanitize errors/diagnostics and avoid secret exposure. **[Implemented]**
5. **SEC-005** - HTTPS with standard certificate validation. **[Implemented]**
6. **SEC-006** - prevent cross-connection data bleed. **[Implemented (state + network staleness checks)]**

## 6. Account listing and searching

1. **ACT-001** - active connection name appears in breadcrumbs. **[Implemented]**
2. **ACT-002** - account/subaccount names and IDs shown. **[Implemented (live API-backed)]**
3. **ACT-003** - parent expand/collapse. **[Implemented]**
4. **ACT-004** - search by name and ID. **[Implemented]**
5. **ACT-005** - account data isolated by active connection. **[Implemented]**

## 7. Site discovery

1. **SITE-001** - Selecting an account or subaccount opens its Sites view. **[Implemented (0.2.0)]**
2. **SITE-002** - Sites show domain and site ID, sorted by domain. **[Implemented (0.2.0)]**
3. **SITE-003** - Local case-insensitive search matches domain and site ID and reports filtered count. **[Implemented (0.2.0)]**
4. **SITE-004** - Site discovery paginates sequentially and prevents duplicate/repeated pages. **[Implemented (0.2.0)]**
5. **SITE-005** - Site data is cached in memory for the Sites view and refreshed on entry or explicit refresh. **[Implemented (0.2.0)]**
6. **SITE-006** - Loading progress, empty, retry/error, and incomplete-result states are displayed. **[Implemented (0.2.0)]**
7. **SITE-007** - Site data and outstanding requests are isolated by account, connection, and credential generation. **[Implemented (0.2.0)]**

## 8. Read-only Site Management and Data Center discovery

1. **DC-001** - Selecting a site opens Site Management with the site identity and Data Center option. **[Implemented (0.2.0)]**
2. **DC-002** - Data Center view fetches configuration through documented Imperva v3 GET and displays read-only fields and origin servers grouped by data center. **[Implemented (0.2.0)]**
3. **DC-003** - Data Center supports multiple configurations/data centers/servers, loading, empty, retry/error, and pull-to-refresh states. **[Implemented (0.2.0)]**
4. **DC-004** - Data Center requests are cancelled on view exit; stale results are rejected across sites, connections, and credential generations. **[Implemented (0.2.0)]**
5. **DC-005** - Breadcrumb navigation to Sites and Site Management preserves Sites search/cache state. **[Implemented (0.2.0); scroll restoration covered by NavigationStack view retention]**
6. **DC-006** - Configuration mutation endpoints/actions are not implemented. **[Implemented (read-only scope)]**

## 9. Imperva API communication

1. **API-001** - credential validation against documented Imperva endpoints. **[Implemented]**
2. **API-002** - documented Imperva Cloud WAF endpoints only. **[Implemented]**
3. **API-003** - live account/subaccount discovery. **[Implemented]**
4. **API-004** - pagination for list endpoints. **[Implemented]**
5. **API-005** - HTTP + Imperva application-level error handling. **[Implemented]**
6. **API-006** - rate-limit handling. **[Implemented (bounded retry + Retry-After support)]**
7. **API-007** - safe, explicit user-facing API failure messaging. **[Implemented]**

## 10. Testing

1. **TST-001** - active connection transition tests. **[Implemented]**
2. **TST-002** - session invalidation on active switch. **[Implemented]**
3. **TST-003** - credential persistence/replacement tests. **[Implemented]**
4. **TST-004** - API request/response/pagination tests. **[Implemented (0.2.0 site coverage)]**
5. **TST-005** - UI workflow tests for key management/navigation. **[Implemented (alpha baseline)]**
6. **TST-006** - Site schema, pagination, search, and stale-response isolation tests. **[Implemented (0.2.0)]**
7. **TST-007** - Data Center request/schema/error, cache/isolation, and end-to-end breadcrumb navigation tests. **[Implemented (0.2.0; automated verification)]**

## 11. Remaining gaps

- Expand API and UI tests for additional tenant-specific response variants.
- Execute live tenant verification for documented but environment-dependent reseller/permission edge cases.
- Additional robustness passes for partial-result UX and retry telemetry.
