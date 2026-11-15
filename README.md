# WAF Manager

WAF Manager is an unofficial, minimalist native iOS application for managing **Imperva Cloud WAF** connections and browsing account hierarchy data.

> This project is independent and is **not affiliated with, endorsed by, or sponsored by Imperva**.

## Overview

WAF Manager currently focuses on a simple operator workflow:

- Manage multiple Imperva API connections.
- Select one active connection.
- Navigate to account and subaccount listings for the active connection.

The current codebase delivers UI + persistent credential management milestones with mock account data and no production Imperva API communication.

## Project Objectives

- Keep the app focused on Imperva Cloud WAF only.
- Provide clear and secure credential management workflows.
- Keep navigation simple and consistent across all screens.
- Maintain strong connection isolation when switching active connections.
- Build incrementally with test coverage for critical state logic.

## Current Development Status

- Version status: **0.1.0-alpha.2 (in progress)**
- Stability: early pre-release
- Data source: mock/in-memory
- Persistence: implemented for connection metadata and credentials

## Implemented Functionality

- Shared navigation banner component on application screens.
- API key list view with `Accounts`, `Manage`, and `Make Active` actions.
- Add API key screen with `Save`, `Cancel`, and `Test Connection` actions.
- Manage API key screen with editable name/API ID, explicit replace flow, `Make Active`, `Save`, and delete confirmation.
- Replace API key screen with empty secure input and test/save/cancel actions.
- Active connection manager with UUID-based connections.
- Keychain-backed credential storage using generic password items.
- UserDefaults-backed connection metadata and active connection persistence.
- Startup reconciliation for metadata + credential availability.
- Active connection state rules covered by unit tests.
- Expanded unit tests for credential storage, persistence, failure handling and reconciliation.
- UI tests for add/manage/replace/delete/navigation/active restore workflows.
- Accounts screen with per-connection mock parent/subaccount data, expand/collapse, and search.

## Planned Functionality

- Imperva API client integration with authenticated connection validation.
- Live account/subaccount discovery with pagination and error handling.
- Additional API behavior coverage (transport errors, pagination, response decoding).
- Site/origin management in later releases.

## Technology Stack

- Swift
- SwiftUI
- Observation (`@Observable`, `@Bindable`)
- Security framework (Keychain Services)
- UserDefaults
- Swift Testing (unit tests)
- XCTest (UI tests)
- Xcode project (`.xcodeproj`)

## Development Prerequisites

- macOS with Xcode installed.
- iOS Simulator runtime installed.
- Apple developer command line tools (bundled with Xcode).

## Build and Run (Xcode)

1. Open `WAFManager.xcodeproj` in Xcode.
2. Select the `WAFManager` scheme.
3. Select an iOS Simulator device.
4. Press Run.

Optional command-line build/test examples:

```bash
cd /Users/blaine/Documents/Projects/Swift/WAFManager
xcodebuild -project WAFManager.xcodeproj -scheme WAFManager -destination 'platform=iOS Simulator,name=iPhone 18 Pro' build
xcodebuild -project WAFManager.xcodeproj -scheme WAFManager -destination 'platform=iOS Simulator,name=iPhone 18 Pro' test -only-testing:WAFManagerTests
xcodebuild -project WAFManager.xcodeproj -scheme WAFManager -destination 'platform=iOS Simulator,name=iPhone 18 Pro' test -only-testing:WAFManagerUITests
```

## Security and Credential Storage Overview

Current milestone behavior:

- API key entry uses `SecureField` in UI.
- Existing API keys are not shown in management views.
- API IDs and API keys are stored in iOS Keychain.
- Connection names, UUIDs, and active connection UUID are stored in UserDefaults.

Planned security architecture:

- No credential logging and explicit confirmation on destructive actions.
- Network/API error mapping and live validation in alpha.3.
- HTTPS-only Imperva API communication with standard certificate validation in alpha.3.

## Documentation

- Requirements: [`docs/requirements.md`](docs/requirements.md)
- Architecture: [`docs/architecture.md`](docs/architecture.md)
- Imperva API reference notes: [`docs/imperva-api-reference.md`](docs/imperva-api-reference.md)
- Release roadmap: [`docs/roadmap.md`](docs/roadmap.md)
