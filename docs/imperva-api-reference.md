# Imperva Cloud WAF API Reference

See also: [`requirements.md`](requirements.md), [`architecture.md`](architecture.md), [`roadmap.md`](roadmap.md)

This document summarizes the Imperva endpoints used by the 0.2.0 implementation.

## Official Documentation References

- Imperva Cloud Application Security API docs:
  - https://docs.imperva.com/bundle/cloud-application-security/page/api/api.htm
- Imperva Site Management API definition (OpenAPI):
  - https://docs.imperva.com/bundle/api-docs/page/site-management-api-definition.htm
- Official Site Management OpenAPI YAML:
  - https://docs-cybersec-be.thalesgroup.com/bundle/api-docs/page/site_management.yaml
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
- The linked Cloud WAF OpenAPI documents the `x-API-Id` and `x-API-Key` authentication headers; no live tenant verification was performed for this change.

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

4. **List Sites**
   - Method: `POST`
   - Path: `/api/prov/v1/sites/list`
   - Parameters: `account_id`, `page_num`, `page_size`
   - Selecting an account returns sites in that account and its subaccounts.

5. **Get Site Data Center Configuration**
   - Method: `GET`
   - Path: `/api/prov/v3/sites/{extSiteId}/data-centers-configuration`
   - Required parameter: `extSiteId` as an integer path parameter.
   - The official OpenAPI operation defines no `caid` query parameter; the selected site owner account ID is not sent to this operation.
   - Authentication: `x-API-Id` and `x-API-Key` headers.
   - Read-only in this application; the corresponding `PUT` operation is not implemented.

## Pagination

- `page_num` starts at `0`; site listing uses `page_size=100` (the documented maximum).
- The published site-list response schema has no documented total-count or next-page field. The implementation stops on a short page; this is a pagination completion assumption, not a completion property documented by Imperva.
- Site IDs are deduplicated and repeated page contents stop pagination; data already retrieved is retained and marked incomplete if a later page fails.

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

- Data Center v3 success response: `data[]` contains configuration objects directly; unlike v1 operations, it has no `res` envelope. Each configuration may include global settings, multiple `dataCenters[]`, and each data center's `servers[]` origin records.
- Data Center v3 error response: `errors[]` may include `id`, `status`, `code`, `message`, `title`, `detail`, and `field`. Error body details are not surfaced in UI errors or logs.

For `List Sites`, the official Cloud WAF OpenAPI defines a result envelope with `res`, `res_message`, `debug_info`, and the site-status array property `ApiResultSiteStatus`; each site status includes `site_id` (int64) and `domain`, with account ID and display name also represented in the schema. The app decodes and displays site ID/domain only. The decoder additionally accepts a `sites` array for response-fixture compatibility. Site IDs are retained without numeric precision loss.

## HTTP and Application Errors

Handled categories:

- HTTP `401` -> authentication failed
- HTTP `403` -> authorization failed
- HTTP `429` -> rate limited (`Retry-After` parsed when present)
- HTTP `5xx` -> server error
- Network, timeout, TLS, redirect, cancellation errors
- HTTP 200 with non-zero `res` -> Imperva v1 application-level failure
- Data Center v3 HTTP errors are handled by status without exposing the structured error body.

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
- Site-list behavior and account/subaccount inclusion still require live tenant verification; no production credentials were used.
- The short-page pagination completion condition is an implementation assumption because the published response schema does not define a total or next-page marker.
