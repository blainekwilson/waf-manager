# Imperva Cloud WAF API Reference Notes

See also: [`requirements.md`](requirements.md), [`architecture.md`](architecture.md), [`roadmap.md`](roadmap.md)

This document tracks verified and unverified API details for WAF Manager integration work.

## 1. Official API documentation references

- Imperva Web API Composer repository (provided starting point):
  - https://github.com/imperva/imperva-web-api-composer
- Additional Imperva official endpoint documentation links:
  - **Unverified** (to be added after documentation validation during 0.1.0-alpha.3 work)

## 2. API base URL

- Imperva Cloud WAF API base URL for this app:
  - **Unverified** (not yet validated against official Imperva docs in this repository)

## 3. Authentication

- Credential model used by WAF Manager UI:
  - API ID
  - API Key
- Exact authentication headers, signing rules, and token/session behavior:
  - **Unverified**

## 4. Connection validation

- Planned behavior:
  - Validate supplied API ID/API Key against a documented Imperva endpoint.
- Concrete endpoint path, required parameters, and expected response:
  - **Unverified**

## 5. Account discovery

- Planned behavior:
  - Retrieve parent account list for the active connection.
- Concrete account-list endpoint path, method, and response schema:
  - **Unverified**

## 6. Subaccount discovery

- Planned behavior:
  - Retrieve subaccounts associated with each parent account.
- Concrete endpoint/path/query model:
  - **Unverified**

## 7. Pagination

- Requirement:
  - API pagination must be supported for list endpoints.
- Pagination mechanism (cursor/page/offset/limit), field names, and bounds:
  - **Unverified**

## 8. HTTP errors

- Requirement:
  - Handle non-2xx responses safely and map to user-facing errors.
- Imperva-specific HTTP error payload structure:
  - **Unverified**

## 9. Imperva application-level errors

- Requirement:
  - Handle application-level error objects returned in successful/unsuccessful HTTP responses.
- Error object schema and codes:
  - **Unverified**

## 10. Rate limits

- Requirement:
  - Respect documented Imperva API rate limits.
- Limit headers, quotas, and retry windows:
  - **Unverified**

## 11. Response models

- Current app model needs:
  - Connection test result.
  - Parent account (`name`, `accountID`).
  - Subaccount (`name`, `accountID`).
- Official Imperva JSON response schemas for these operations:
  - **Unverified**

## Current implementation status

- No Imperva API calls are currently implemented.
- Current connection tests are mock-only (non-empty value checks).
- Current accounts/subaccounts are mock data generated in memory.

## Verification policy for implementation

Before adding any API call, verify all of the following against official Imperva docs:

1. Endpoint path
2. HTTP method
3. Authentication requirements
4. Request parameters/body
5. Response fields and error models
6. Pagination behavior
7. Rate limit behavior

Unverified details in this document must remain unimplemented until confirmed.
