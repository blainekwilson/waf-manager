# WAF Manager

WAF Manager is an unofficial, minimalist native iOS application for managing Imperva Cloud WAF connections and browsing account and site data.

> This project is independent and is not affiliated with, endorsed by, or sponsored by Imperva.

## Overview

WAF Manager focuses on a simple operator workflow:

- Manage multiple Imperva API connections.
- Keep one active connection.
- Validate credentials using documented Imperva endpoints.
- Browse live account and subaccount hierarchy data.

## Current Development Status

- Version status: **0.2.0 (site discovery and read-only Data Center discovery implemented; live tenant verification pending)**
- Platform: iOS (SwiftUI)
- API provider scope: Imperva Cloud WAF only

## Implemented Functionality

- Shared navigation banner and clickable breadcrumbs.
- API key list with `Accounts`, `Manage`, and `Make Active` actions.
- Add/manage/replace/delete credential flows with confirmation and secure key entry.
- Persistent connection metadata + active connection in UserDefaults.
- Persistent API ID/API key in Keychain (`kSecAttrAccessibleWhenUnlockedThisDeviceOnly`).
- Live connection validation against Imperva account status endpoint.
- Live account discovery via account status, managed accounts, and subaccount endpoints.
- Pagination support for managed account and subaccount listing.
- Account-scoped site discovery with sequential pagination, in-memory view-lifetime caching, progress, and partial-result reporting.
- Alphabetical site listing, case-insensitive local search by domain or site ID, and pull-to-refresh.
- Site Management navigation and read-only Data Center configuration/origin server display through the Imperva v3 GET API.
- Data Center edit screen for SINGLE_SERVER and SINGLE_DC with one or two origins; local validation, confirmation, preflight concurrency check, PUT and GET verification are implemented but require nonproduction tenant testing.
- Connection isolation and stale-response protections through session/token checks.
- Unit and UI test coverage for core workflows.

## Remaining Work

- Imperva Data Center PUT request schema and configuration semantics have not been validated against a live tenant. Test only on a dedicated nonproduction site before making any operational changes.
- Live tenant verification for documented permission and response variants remains outstanding.
- Final release security review and additional UI test hardening remain outstanding.

## Technology Stack

- Swift, SwiftUI
- URLSession + async/await
- Codable
- Security framework (Keychain Services)
- UserDefaults
- Swift Testing (unit tests)
- XCTest (UI tests)

## Development Prerequisites

- macOS with Xcode installed.
- iOS simulator runtime available.

## Build and Run (Xcode)

1. Open `WAFManager.xcodeproj` in Xcode.
2. Select the `WAFManager` scheme.
3. Choose an available iOS simulator.
4. Run.

CLI example (use an installed simulator name):

```bash
cd /Users/blaine/Documents/Projects/Swift/WAFManager
xcodebuild -scheme WAFManager -destination 'platform=iOS Simulator,name=iPhone 17' build
```

## Security and Credential Storage

- API keys are entered only through `SecureField` and are never displayed after save.
- API IDs and API keys are stored in Keychain.
- Connection names, UUIDs, and active connection UUID are stored in UserDefaults.
- Errors shown in UI are sanitized and do not expose credential values.

## Documentation

- Requirements: [`docs/requirements.md`](docs/requirements.md)
- Architecture: [`docs/architecture.md`](docs/architecture.md)
- Imperva API reference: [`docs/imperva-api-reference.md`](docs/imperva-api-reference.md)
- Roadmap: [`docs/roadmap.md`](docs/roadmap.md)
