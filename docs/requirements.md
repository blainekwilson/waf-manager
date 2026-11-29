# WAF Manager Requirements

See also: [README.md](../README.md), [architecture.md](architecture.md), [imperva-api-reference.md](imperva-api-reference.md), and [roadmap.md](roadmap.md).

**Scope:** Imperva Cloud WAF only. **Release target:** v1.0.0. This document describes the implementation in the November 29, 2026 project archive, not a certification of all API behavior or a claim that every test has passed. **Implemented** means identifiable in source; **Live-used** means the developer has reported successful real-environment use; **Verification pending** identifies cases requiring further tests.

## 1. Application scope

1. **APP-001** — Support Imperva Cloud WAF exclusively. **[Implemented]**
2. **APP-002** — Support account/subaccount/site discovery, read-only Data Center inspection, and narrowly scoped origin configuration editing. **[Implemented]** (replaces the obsolete read-only-only 0.2.0 scope)
3. **APP-003** — Keep the mobile administration workflow focused; do not attempt to replicate the full Imperva console. **[Implemented]**

## 2. Common navigation

1. **NAV-001** — Display a reusable navigation banner. **[Implemented]**
2. **NAV-002** — Display `WAF Manager` as the top-left navigation action. **[Implemented]**
3. **NAV-003** — Display `API Keys` as the top-right navigation action. **[Implemented]**
4. **NAV-004** — `WAF Manager` navigates to accounts for the active connection, or to API Keys if no connection is active. **[Implemented]**
5. **NAV-005** — `API Keys` opens the connection list. **[Implemented]**
6. **NAV-006** — Display clickable breadcrumbs on applicable screens, including Sites, Site Management, Data Center and Edit Data Center. **[Implemented]**
7. **NAV-007** — Preserve Sites state while navigating to a site and its Data Center configuration. **[Implemented; UI behavior should be regression-tested]**

## 3. API key workflows

1. **KEY-001** — Display the connection name and visible API ID in the connection list. **[Implemented]**
2. **KEY-002** — Indicate the active connection. **[Implemented]**
3. **KEY-003** — Offer `Accounts` and `Manage` from the connection list. **[Implemented]**
4. **KEY-004** — Offer `Make Active` for inactive connections. **[Implemented]**
5. **KEY-005** — Provide `Add API Key`. **[Implemented]**
6. **KEY-006..KEY-020** — Provide the agreed add, manage, replace, delete, confirmation and input-validation workflows. **[Implemented]**; see UI and connection manager source for individual behaviors.
7. **KEY-021** — Test credentials through the live API during relevant add/manage/replace workflows. **[Implemented]**
8. **KEY-022** — Testing credentials does not activate a different connection. **[Implemented]**
9. **KEY-023** — Permit temporarily revealing a newly entered API Key with an eye toggle; never reveal an existing saved API Key in the management screen. **[Implemented]**

## 4. Active connection management

1. **CON-001..CON-009** — Apply the one-active-or-none rules, automatic activation for a sole connection, and deletion transition rules. **[Implemented]**
2. **CON-010** — Invalidate and clear data from the previous connection on selection changes. **[Implemented]**
3. **CON-011** — Persist non-sensitive connection metadata and active connection UUID in UserDefaults. **[Implemented]**
4. **CON-012** — Scope Data Center edit sessions to the active connection, credential generation and selected site. **[Implemented]**

## 5. Credential storage and security

1. **SEC-001** — Store API ID and API Key in the iOS Keychain. **[Implemented]**
2. **SEC-002** — Do not display existing saved API Keys. **[Implemented]**
3. **SEC-003** — Use `kSecAttrAccessibleWhenUnlockedThisDeviceOnly` for Keychain credentials. **[Implemented]**
4. **SEC-004** — Avoid exposing credentials in user-facing errors and diagnostics. **[Implemented in reviewed paths; full history/log audit pending]**
5. **SEC-005** — Require HTTPS and standard TLS certificate validation. **[Implemented]**
6. **SEC-006** — Discard results from stale requests/connections. **[Implemented]**
7. **SEC-007** — Require explicit confirmation before submitting a configuration-changing update. **[Implemented]**
8. **SEC-008** — Do not automatically retry an uncertain Data Center PUT. **[Implemented in dedicated update path]**

## 6. Account listing and searching

1. **ACT-001** — Identify the active connection in account navigation. **[Implemented]**
2. **ACT-002** — Show account and subaccount names and IDs from the live API. **[Implemented]**
3. **ACT-003** — Expand and collapse parent accounts. **[Implemented]**
4. **ACT-004** — Search accounts by name or identifier. **[Implemented]**
5. **ACT-005** — Isolate account data by active connection. **[Implemented]**

## 7. Site discovery

1. **SITE-001** — Selecting an account/subaccount opens its Sites view. **[Implemented]**
2. **SITE-002** — Display site domain and site ID, ordered by domain. **[Implemented]**
3. **SITE-003** — Search in memory by domain or site ID, with a filtered count. **[Implemented]**
4. **SITE-004** — Retrieve list pages sequentially, deduplicate IDs and detect repeated pages. **[Implemented]**
5. **SITE-005** — Cache site data in memory during navigation and allow refresh. **[Implemented]**
6. **SITE-006** — Display progress, empty/error/retry and partial-results states. **[Implemented]**
7. **SITE-007** — Guard site results by account, active connection and credential generation. **[Implemented]**

## 8. Site Management and read-only Data Center view

1. **DC-001** — Selecting a site opens Site Management, showing the site identity and the `Data Center` option. **[Implemented]**
2. **DC-002** — Retrieve Data Center configuration via the Imperva v3 GET and display configuration/origin details as read-only information. **[Implemented]**
3. **DC-003** — Support multiple returned Data Centers/servers in the *read-only* display; show loading, empty, error/retry and refresh states. **[Implemented]**
4. **DC-004** — Cancel or reject stale Data Center responses when navigation, site, connection or credential context changes. **[Implemented]**
5. **DC-005** — Allow navigation back to Sites and Site Management while retaining site search/cache state. **[Implemented; scroll restoration should be verified manually]**
6. **DC-006** — Preserve the read-only Data Center view while adding a separate edit workflow for eligible configurations. **[Implemented]** (supersedes the earlier prohibition on mutation)

## 9. Data Center and origin editing

1. **EDIT-001** — Show an Edit action for eligible configurations; give a reason when editing is unsupported. **[Implemented]**
2. **EDIT-002** — Edit only **one configuration with exactly one Data Center**, with mode `SINGLE_SERVER` (one origin) or `SINGLE_DC` (one or two origins); retain other layouts as read-only. **[Implemented]**
3. **EDIT-003** — Always require Origin Server 1; permit editing its address but not removing it. **[Implemented]**
4. **EDIT-004** — In `SINGLE_DC`, permit adding, editing and removing Origin Server 2, with a maximum of two editable origins. **[Implemented]**
5. **EDIT-005** — Permit mode switching between `SINGLE_SERVER` and `SINGLE_DC`; keep Data Center mode separate from `ipMode` (`SINGLE_IP`/`MULTIPLE_IP`). **[Implemented]**
6. **EDIT-006** — Validate required addresses, supported IP/hostname formats, duplicate origins, server modes and minimum available server constraints. **[Implemented with configuration-dependent restrictions]**
7. **EDIT-007** — Preserve existing origin/Data Center IDs and non-edited configuration properties in a dedicated update DTO. **[Implemented as best-effort serialization, including additional JSON properties; see API limitations]**
8. **EDIT-008** — Require explicit review/confirmation before PUT and protect unsaved changes when navigating away. **[Implemented]**
9. **EDIT-009** — Re-fetch and compare the original configuration immediately before PUT; refuse to overwrite a detected intervening change. **[Implemented; not an atomic conditional-update guarantee]**
10. **EDIT-010** — Submit the configuration using the Imperva v3 PUT endpoint and current credentials. **[Implemented; selected live origin updates reported successful]**
11. **EDIT-011** — Read back the configuration after PUT and compare against the proposed configuration. **[Implemented]**
12. **EDIT-012** — On ambiguous PUT outcome, GET the current configuration rather than automatically repeat the PUT. **[Implemented]**
13. **EDIT-013** — Reject updates when session identity, credential generation or selected site context is stale. **[Implemented]**
14. **EDIT-014** — Keep unsupported layouts viewable but non-editable. **[Implemented]**

## 10. Imperva API communication

1. **API-001** — Validate API credentials through an account-status operation. **[Implemented]**
2. **API-002** — Use Imperva Cloud WAF endpoints only. **[Implemented]**
3. **API-003** — Discover accounts and subaccounts. **[Implemented]**
4. **API-004** — Paginate list operations. **[Implemented]**
5. **API-005** — Map HTTP and API application errors. **[Implemented]**
6. **API-006** — Use bounded retries for eligible read-only operations and handle HTTP 429 / Retry-After. **[Implemented]**
7. **API-007** — Present sanitized user-facing API errors. **[Implemented]**
8. **API-008** — GET and PUT v3 Data Center configuration, using different response handling from v1 when required. **[Implemented]**
9. **API-009** — Use a dedicated, non-auto-retrying PUT path and distinguish rejected from indeterminate outcomes. **[Implemented]**

## 11. Testing

The project archive contains unit test and UI test source files; this documentation update did **not** run the Xcode test suite.

1. **TST-001..TST-003** — Connection lifecycle, active selection, and credential storage/replacement test cases. **[Test source present]**
2. **TST-004..TST-006** — Imperva request/response, pagination, site search and stale-response tests. **[Test source present]**
3. **TST-007** — Data Center GET, state isolation and breadcrumb tests. **[Test source present / coverage should be reconfirmed]**
4. **TST-008** — Edit eligibility, mode changes, origin add/remove, address validation, update payload and verification logic. **[Test source present in `OriginServerEditorTests.swift`; execution pending]**
5. **TST-009** — Run full Xcode build, unit and UI suites, and verify selected nonproduction configuration/failure scenarios before release. **[Verification pending]**

## 12. Release checks and limitations

- Complete source and Git-history review for sensitive credentials, debug output and employer/customer information.
- Verify the complete Xcode test suite on the intended Xcode/iOS toolchain.
- Confirm account-permission variants and the PUT request semantics (including any account-context parameter requirements) against the targeted Imperva environment.
- Keep editing scoped to one Data Center and at most two origins. Complex configurations must remain read-only.
- A preflight GET/compare does not eliminate the race between checking and writing; users should coordinate changes as needed.
- Origin changes can affect traffic. Live use has been reported, but exhaustive production and failure-path validation is not claimed.
