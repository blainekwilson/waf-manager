# WAF Manager

**WAF Manager** is an unofficial, minimalist iPhone application for administering **Imperva Cloud WAF**. It provides a focused path from API connections to accounts, sites, and origin-server settings without requiring the full web console for every operation.

> **Independent project.** WAF Manager is not affiliated with, endorsed by, or sponsored by Imperva or Thales.

## Project status

**Target public release: v1.0.0 — release preparation.** The application has met its original functional goals, and selected origin-configuration changes have been successfully performed against a live Imperva environment. This README does not claim that every configuration variant or failure scenario has been tested.

No additional features are currently planned. Bug fixes or API compatibility changes may be considered, but ongoing support is not guaranteed.

## Features

### API connections

- Add, name, manage, and remove multiple Imperva API connections.
- Show the API ID while keeping saved API keys out of the interface.
- Test credentials before saving; explicitly select an active connection.
- Automatically activate a connection when it is the only configured one.
- Enter a new or replacement API key with a visibility toggle. Saved keys are not revealed by the management screen.
- Persist connection metadata and active selection across launches.

### Accounts and sites

- Retrieve the authorized account and subaccount hierarchy.
- Navigate accounts and subaccounts using the shared navigation banner and breadcrumbs.
- Load sites for a selected account, including subaccount sites where returned by Imperva.
- Retrieve paginated site results, with loading progress and partial-result/error handling.
- Search the in-memory site list by domain name or site ID and refresh it when needed.
- Open a site's management screen and inspect its Data Center configuration.

### Data Center and origin management

- Display Data Center settings and origin-server details from the Imperva v3 API.
- Edit eligible configurations with one Data Center and one or two origin servers:
  - `SINGLE_SERVER` — one origin server.
  - `SINGLE_DC` — one or two origin servers.
- Change supported origin addresses, add or remove the second origin server, and switch between those two modes where supported by the current configuration.
- Validate the proposed change, display a confirmation, check for intervening configuration changes, submit an update, and fetch the configuration again for verification.
- Keep unsupported configurations read-only rather than coercing or truncating them to fit the editor.

**Operational caution:** Updating origin addresses or Data Center mode can interrupt application traffic. Review the proposed change and use appropriately scoped credentials. Start with a nonproduction site when evaluating the application in a new environment.

## Supported configurations and limitations

The editor is intentionally narrow. In the inspected implementation, editing requires **one configuration containing exactly one Data Center** and a compatible `SINGLE_SERVER` or `SINGLE_DC` origin layout. It also validates required Data Center/server identity fields and supported IP-mode combinations. Other configurations remain viewable but may not be editable.

- Editing is limited to at most two origin servers; the read-only view can display other configurations.
- Some configurations, including incomplete origin identity information or certain load-balancing arrangements, may be refused to avoid unsafe updates.
- The application supports **Imperva Cloud WAF only**; it is not a multi-vendor WAF console.
- API access and behavior depend on the account type, API permissions, and Imperva's currently supported endpoints.
- Account-scoped site listings can include sites in subaccounts, according to the API behavior.
- Site lists are cached in memory during navigation; no persistent site inventory database is used.
- This tool does not replace organizational change approval, access controls, or production monitoring.

## Requirements

- A Mac with a compatible Xcode installation and the iOS platform installed.
- An iPhone or iOS Simulator supported by the project's deployment target.
- An Imperva Cloud WAF API ID and API key with permissions for the intended operations.
- An Apple development team configured in Xcode if installing on a physical iPhone.

> **Version/build configuration:** This README describes the intended **v1.0.0** release. The November 29 source archive's Xcode configuration still lists `MARKETING_VERSION` as `1.0` and an iOS deployment target of `27.2`. Verify or adjust those values for the actual SDK/devices you intend to support before making the release public. The archive has not been built or run in this documentation pass.

## Build and run

1. Clone the repository:

   ```bash
   git clone https://github.com/blainekwilson/waf-manager.git
   cd waf-manager
   ```

2. Open **`WAFManager.xcodeproj`** in Xcode.
3. Select the **WAFManager** scheme and an available iPhone simulator or connected iPhone.
4. For a physical device, configure your signing team and, if necessary, a locally unique bundle identifier under the application target's **Signing & Capabilities** settings.
5. Build and run with **Command–R**.

To build from the command line after confirming the project and scheme exist:

```bash
xcodebuild -project WAFManager.xcodeproj \
  -scheme WAFManager \
  -destination 'generic/platform=iOS Simulator' \
  build
```

Run the available tests from Xcode with **Command–U**. An iOS simulator destination and appropriate signing/toolchain configuration are required; tests have not been executed as part of preparing this README.

## First use

1. Open **API Keys** and add a named connection (for example, *Production* or *Development*).
2. Enter the Imperva **API ID** and **API Key**, then test the connection.
3. Save it and select **Accounts**. When only one connection exists, it becomes active automatically.
4. Select an account or subaccount, search or browse its sites, then select a site.
5. Open **Data Center** to inspect the origin configuration. Where eligible, use **Edit** to propose and confirm an update.

Use a credential with the fewest permissions necessary for the operations you intend to perform.

## Security and data handling

- API IDs and API keys are stored using iOS **Keychain Services**, with the device-only `kSecAttrAccessibleWhenUnlockedThisDeviceOnly` accessibility setting.
- Connection names, UUIDs, and the selected connection identifier are stored in **UserDefaults**; API keys are not.
- The currently configured API ID is visible. Existing saved API keys are not shown by the application; the visibility control applies to newly entered values.
- The HTTP client uses Apple's **URLSession**, an ephemeral session configuration, and standard TLS validation. Its implementation also prevents redirects from forwarding authenticated requests.
- Account and site data are held in application memory during use. The client includes protections against applying responses from an obsolete active connection or request.
- The project does not include a backend service or third-party telemetry dependency in the inspected source.

**Before deploying or publishing:** Review the code and Git history for accidentally committed keys, internal domains, customer/account data, debug output, screenshots, or proprietary information. The project's public availability does not constitute a security certification.

## Technology

- Swift and SwiftUI
- URLSession, async/await, Codable
- Security framework / Keychain Services
- UserDefaults
- Swift Testing for unit tests
- XCTest for UI tests

## Documentation

- [Requirements](docs/requirements.md)
- [Architecture](docs/architecture.md)
- [Imperva API reference](docs/imperva-api-reference.md)
- [Development roadmap](docs/roadmap.md)

**Documentation note:** Some existing `docs/` files in the November 29 archive still describe the project as read-only or refer to earlier alpha milestones. Those documents should be updated to reflect the completed edit functionality before the v1.0.0 public release.

## License

WAF Manager is intended to be released under the **MIT License**. See [LICENSE](LICENSE). Include the `LICENSE` file in the repository root before publishing. This README is not a substitute for the license text.

## Disclaimer and maintenance

This software is provided **as is**, without warranty, under the terms of its license. It is not an official Imperva product. The user is responsible for credential security, authorization, change approval, testing, and the operational consequences of any configuration changes.

WAF Manager was created for a specific operational need and has met that need. No feature expansion or guaranteed maintenance schedule is planned.
