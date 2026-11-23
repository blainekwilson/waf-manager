# WAF Manager Roadmap

See also: [`README.md`](../README.md), [`requirements.md`](requirements.md), [`architecture.md`](architecture.md)

## 0.1.0-alpha.1

Status: **Completed**

- Basic application UI.
- Navigation banner and breadcrumbs.
- API key management screens.
- In-memory connection management.
- Mock accounts and subaccounts.
- Initial unit tests.

## 0.1.0-alpha.2

Status: **Completed**

- Keychain integration.
- Persistent connection metadata.
- Active connection persistence.
- Credential management tests.

## 0.1.0-alpha.3

Status: **Implemented (hardening in progress)**

- Imperva API client for account operations.
- Live connection validation.
- Live account/subaccount discovery.
- Pagination for account list endpoints.
- HTTP + Imperva application-level error handling.
- Connection isolation and stale response protections.
- Fixture-backed automated testing path (no live credentials in tests).

## 0.1.0

Status: **Planned**

- Additional edge-case integration tests.
- UI test hardening for account loading and refresh scenarios.
- Security review and release-readiness pass.
- Documentation finalization.

## 0.2.0

Status: **Implemented; automated tests pass; live tenant verification pending**

- Site listing, sequential pagination, local search, refresh, progress, and partial-result handling.
- Site Management navigation and read-only Data Center configuration/origin server discovery using the verified v3 API.
- Configuration changes and origin management remain out of scope.

## 0.3.0

Status: **Planned**

- Origin management.
- Origin configuration validation.
- Configuration change verification.

## Beyond 0.3.0

Future releases will add additional Imperva Cloud WAF management capabilities as requirements are defined.
