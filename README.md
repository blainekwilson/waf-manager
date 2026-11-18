# WAF Manager

WAF Manager is an unofficial, minimalist native iOS application for managing Imperva Cloud WAF connections and browsing account hierarchy data.

> This project is independent and is not affiliated with, endorsed by, or sponsored by Imperva.

## Overview

WAF Manager focuses on a simple operator workflow:

- Manage multiple Imperva API connections.
- Keep one active connection.
- Validate credentials using documented Imperva endpoints.
- Browse live account and subaccount hierarchy data.

## Current Development Status

- Version status: **0.1.0-alpha.3 (implemented, hardening in progress)**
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
- Connection isolation and stale-response protections through session/token checks.
- Unit and UI test coverage for core workflows.

## Planned Before 0.1.0

- Additional edge-case tests for account discovery and UI loading/refresh.
- Hardening for partial-discovery UX and retry telemetry.
- Final release security review and documentation polish.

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
