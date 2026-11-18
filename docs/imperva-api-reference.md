# Imperva Cloud WAF API Reference

See also: [`requirements.md`](requirements.md), [`architecture.md`](architecture.md), [`roadmap.md`](roadmap.md)

This document summarizes the Imperva endpoints used by the current implementation.

## Official Documentation References

- Imperva Cloud Application Security API docs:
  - https://docs.imperva.com/bundle/cloud-application-security/page/api/api.htm
- Imperva Web API Composer repository:
  - https://github.com/imperva/imperva-web-api-composer
- Cloud WAF swagger source referenced during implementation:
  - https://github.com/imperva/imperva-web-api-composer/blob/master/src/assets/cwaf/cwaf-v1-swagger-3.json

## API Base URL

- `https://my.imperva.com`

## Authentication

- Current implementation sends:
  - `x-API-Id` header
  - `x-API-Key` header
- Values come from Keychain-backed connection credentials.
- Header-based authentication and endpoint behavior should still be validated against live tenant permutations before 0.1.0 GA.

## Implemented Operations

1. **Get Account Status**
   - Method: `POST`
   - Path: `/api/prov/v1/account`
   - Parameters: optional `account_id` query parameter (not used in initial validation call)

2. **List Managed Accounts**
   - Method: `POST`
   - Path: `/api/prov/v1/accounts/list`
   - Parameters: optional `account_id`, `page_num`, `page_size`

3. **List Subaccounts**
   - Method: `POST`
   - Path: `/api/prov/v1/accounts/listSubAccounts`
   - Parameters: `account_id`, `page_num`, `page_size`

## Pagination

- `page_num` starts at `0`.
- `page_size` uses `100` in current implementation.
- Pagination is sequential and stops when returned item count is less than page size.
- Repeated page fingerprints are treated as pagination failure to avoid loops.

## Response Models

Current decoded fields include:

- Common result envelope:
  - `res`
  - `res_message`
- Account status:
  - `account.account_id`
  - `account.account_name` / `account.user_name` / `account.name`
- Managed accounts list:
  - `accounts[].account_id`
  - `accounts[].account_name` / `accounts[].user_name` / `accounts[].name`
- Subaccounts list:
  - `[].sub_account_id`
  - `[].sub_account_name`

`account_id` and `sub_account_id` support both numeric and string decoding.

## HTTP and Application Errors

Handled categories:

- HTTP `401` -> authentication failed
- HTTP `403` -> authorization failed
- HTTP `429` -> rate limited (`Retry-After` parsed when present)
- HTTP `5xx` -> server error
- Network, timeout, TLS, redirect, cancellation errors
- HTTP 200 with non-zero `res` -> Imperva application-level failure

Mapped Imperva result codes currently include:

- `9415` -> operation not allowed/unsupported for account
- `9403` -> authorization failure
- `2` -> invalid request
- Others -> generic application failure with code

## Rate Limits

- HTTP `429` is interpreted as rate limiting.
- Current implementation uses bounded retries for retryable failures.
- Exact Imperva tenant-level rate-limit policy remains environment-dependent and should be validated in live verification.

## Implementation Notes and Remaining Verification

- The app is read-only with respect to Imperva configuration changes.
- Managed account listing may be unsupported for non-reseller tenants; this is handled as optional capability.
- Additional live verification is still needed for tenant-specific schema/permission variants before 0.1.0 release.
