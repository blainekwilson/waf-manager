# Imperva Cloud WAF API Reference

See also: [requirements.md](requirements.md), [architecture.md](architecture.md), [roadmap.md](roadmap.md).

**Source:** Endpoints and transport behavior below describe the code in the November 29, 2026 WAF Manager archive. Linked official API materials are starting points for independent verification. Where the implementation relies on tenant-specific behavior or assumptions, those are identified explicitly. This documentation pass did not make live Imperva requests.

## Official documentation references

- [Imperva Cloud Application Security API documentation](https://docs.imperva.com/bundle/cloud-application-security/page/api/api.htm)
- [Site Management API definition](https://docs.imperva.com/bundle/api-docs/page/site-management-api-definition.htm)
- [Official Site Management OpenAPI YAML](https://docs-cybersec-be.thalesgroup.com/bundle/api-docs/page/site_management.yaml)
- [Imperva Web API Composer repository](https://github.com/imperva/imperva-web-api-composer)
- [Cloud WAF v1 Swagger source](https://github.com/imperva/imperva-web-api-composer/blob/master/src/assets/cwaf/cwaf-v1-swagger-3.json)

## Connection, host and authentication

- Configured base URL in `LiveImpervaClient`: **`https://my.imperva.com`**.
- Request authentication headers: **`x-API-Id`** and **`x-API-Key`**, populated from the selected Keychain-backed connection.
- Connection validation uses the account status endpoint with no explicit account ID.
- Client uses HTTPS through `URLSession`, an ephemeral configuration, and a redirect-blocking delegate.
- V3 configuration updates include `Content-Type: application/json`.

The application supports multiple locally stored API connections, but each normal request uses the currently selected connection. Validation of another connection does not implicitly activate it.

## Implemented API operations

| Operation | Method | Path | Parameters / behavior |
|---|---|---|---|
| Account status / credential check | `POST` | `/api/prov/v1/account` | Optional `account_id`; omitted during initial validation |
| List reseller-managed accounts | `POST` | `/api/prov/v1/accounts/list` | `account_id`, `page_num`, `page_size` as applicable; reseller-only capability |
| List subaccounts | `POST` | `/api/prov/v1/accounts/listSubAccounts` | `account_id`, `page_num`, `page_size` |
| List sites | `POST` | `/api/prov/v1/sites/list` | Selected `account_id`, `page_num`, `page_size`; sites may include descendants |
| Read Data Center configuration | `GET` | `/api/prov/v3/sites/{extSiteId}/data-centers-configuration` | Numeric `extSiteId` path value |
| **Update Data Center configuration** | **`PUT`** | **`/api/prov/v3/sites/{extSiteId}/data-centers-configuration`** | Numeric `extSiteId` path value; JSON request body; returns v3 response |

**Important implementation detail:** The inspected GET and PUT calls pass an **empty query dictionary** (`query: [:]`) and therefore do **not** send a `caid` query parameter. This matches the current source; it should not be interpreted as proof that `caid` is unnecessary for all tenants or account-permission combinations. Confirm applicable API requirements before relying on cross-account updates.

## Pagination and discovery

- The account/site list API uses zero-based `page_num` and accepts a `page_size` up to the documented maximum of 100.
- The Sites implementation requests pages sequentially, combines results, deduplicates site IDs and identifies repeated page data.
- The implementation generally treats a page shorter than the request size as the end of results. This is a client completion heuristic; no next-page/total-count property is relied upon for the site-list schema.
- Data retrieved before a later-page error can be retained and marked as incomplete rather than silently presented as a complete inventory.
- A selected account's site listing may include sites belonging to subaccounts. Site-owning account identity should not be inferred solely from the account selected for navigation.

## Response models

### V1

V1 response handling includes the familiar `res` / `res_message` application-level envelope. The app implements models for account status, managed account listing, subaccounts and site lists. Relevant site fields include `site_id`, `domain` and account ownership when provided.

The site decoder recognizes the documented site-status array `ApiResultSiteStatus` and an alternate `sites` array used for fixture compatibility. Account IDs support string/numeric decoding in relevant models.

### V3 Data Center configuration

The v3 GET and PUT decode through `ImpervaDataCentersResponse` and use a `data` array of configuration objects rather than assuming a v1 `res` envelope. The source also models structured v3 errors (such as items in `errors[]`), but user-facing errors are sanitized.

The configuration model includes, where returned:

- Root settings such as load-balancing algorithm, failover monitor requirement, Data Center mode, minimum available servers, kickstart URL/user/password, and persistence.
- `dataCenters[]` with ID, name, IP mode, load-balancing/weight, enabled/active/content/region/Origin PoP fields, and additional properties.
- Each Data Center's `servers[]` with origin address, ID, enabled state, server mode, weight, and additional properties.

The read-only UI displays whether a kickstart password is configured, **not its plaintext value**. The PUT serialization can carry an existing `kickStartPass` property forward if it was provided by the GET response; this should be reviewed for each environment's redaction/write semantics.

## Data Center PUT request shape

The current application constructs an `ImpervaDataCentersUpdateRequest` with a top-level `data` array containing one `ImpervaDataCentersConfigurationUpdate` object and its one `dataCenters` record. That record contains the proposed `servers` array.

Conceptual shape (**illustrative field subset, not a complete copy/paste request**):

```json
{
  "data": [
    {
      "dataCenterMode": "SINGLE_DC",
      "dataCenters": [
        {
          "name": "Example Data Center",
          "id": 123,
          "ipMode": "MULTIPLE_IP",
          "servers": [
            {"id": 1001, "address": "192.0.2.10"},
            {"address": "192.0.2.11"}
          ]
        }
      ]
    }
  ]
}
```

Actual updates also carry applicable existing properties. Values above are synthetic examples and must not be used as evidence of required or sufficient API fields. Existing origins retain their IDs; a newly added origin is serialized without an invented server ID. The application maintains separate update DTOs rather than blindly encoding the entire GET response.

### Supported editing and validation

The editor accepts only a returned response with **one configuration and one Data Center**, mode `SINGLE_SERVER` with one origin or `SINGLE_DC` with one or two origins, and suitable ID/address fields. It supports changing origin addresses, switching between these two modes and adding/removing Origin Server 2. Origin Server 1 is mandatory. Other layouts remain read-only.

The Data Center mode (`SINGLE_SERVER`/`SINGLE_DC`) and IP mode (`SINGLE_IP`/`MULTIPLE_IP`) are separate fields. Validation accounts for compatible address types, origin modes, uniqueness, minimum available server settings and weighted-origin constraints. Some valid Imperva configurations are deliberately not editable in this limited UI.

### Update safety workflow

1. Start an edit session capturing site, connection/credential generation and original configuration.
2. Validate the draft and display an explicit update confirmation.
3. Perform a preflight GET and compare with the original configuration; reject a detected concurrent change.
4. Send a **single** authenticated PUT request (no automatic retry).
5. Perform a GET and compare the observed configuration with the proposed state, including selected preserved fields.
6. If the PUT outcome is ambiguous, read back current configuration before reporting verified success or an unverified result.

Preflight GET is not atomic optimistic concurrency control: a change can still occur between GET and PUT. A successful HTTP response alone does not replace post-update verification.

## Error handling and retry policy

- V1 operations inspect HTTP statuses **and** nonzero API result codes.
- HTTP 401/403/429/5xx, timeouts, network/TLS issues, cancellations, redirects, malformed responses and v3 response failures have typed handling paths.
- Read-only discovery operations can use bounded retry handling; HTTP 429 may observe `Retry-After`.
- The Data Center **PUT** follows a dedicated non-auto-retrying path. The client distinguishes rejected updates from requests whose outcome may be unknown (for example, timeouts or response failures).
- User-facing messages do not intentionally display secrets or raw authenticated request/response bodies.

## Known limitations and verification still needed

- Successful use of selected origin edits in a live Imperva environment has been reported, but the documentation update did not reproduce those requests or exercise every configuration.
- Confirm required/optional `caid` behavior for other tenants and subaccount permission models.
- Confirm the exact PUT writable-schema semantics for `kickStartPass`, server IDs, unrecognized properties, and normalization across all relevant account types.
- Verify the client's short-page pagination completion assumption against tenant-specific responses.
- Test additional reseller/authorization outcomes, ambiguous update results and concurrency conflicts on an appropriate nonproduction site.
- Never include live API keys, internal domain inventories, or private configurations in public examples and test fixtures.
