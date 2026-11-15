# WAF Manager - Development Instructions

## Application Overview

WAF Manager is a minimalist native iOS application for managing cloud web application firewalls.

Imperva Cloud WAF is the initial supported provider.

## Technology

- Use Swift and SwiftUI.
- Use native Apple frameworks.
- Use URLSession for HTTP communication.
- Use Codable for JSON serialization.
- Use Keychain Services for credential storage.
- Use UserDefaults for non-sensitive preferences.
- Use Swift Testing for unit tests.
- Use XCTest for UI tests.
- Do not introduce third-party dependencies without approval.

## Architecture

- Separate views, models, services and API clients.
- Keep business logic outside SwiftUI views.
- Centralize API communication.
- Centralize credential management.
- Use dependency injection to support unit testing.
- Use async/await for asynchronous operations.
- Avoid unnecessary abstraction and complexity.

## Security Requirements

- Never hardcode credentials.
- Never store API keys in UserDefaults.
- Store API IDs and API keys in the iOS Keychain.
- Use device-only Keychain accessibility.
- Never display an existing API key.
- Use SecureField when entering new API keys.
- Never log credentials, request authentication data,
  or unredacted sensitive responses.
- Require HTTPS with standard certificate validation.
- Do not bypass App Transport Security.
- Validate all user inputs.
- Handle HTTP and application-level API errors.
- Do not invent undocumented API endpoints.
- Prevent data from one connection appearing under another.
- Never include actual credentials in test fixtures.

## User Interface

- Follow Apple Human Interface Guidelines.
- Support light and dark appearance.
- Use standard SwiftUI controls.
- Maintain a minimalist interface.
- Support accessibility and Dynamic Type.
- Use a common navigation banner.
- WAF Manager links to the active connection's accounts.
- API Keys links to credential management.
- Provide clickable navigation breadcrumbs.

## Code Quality

- Follow Swift API Design Guidelines.
- Use meaningful names.
- Avoid force unwrapping optionals.
- Document public interfaces and non-obvious logic.
- Keep functions focused on a single responsibility.
- Handle errors explicitly.
- Remove unused code and imports.

## Testing

- Include unit tests for business logic.
- Mock network communication.
- Mock credential storage where appropriate.
- Test both successful and unsuccessful operations.
- Test active connection state transitions.
- Test stale response handling after connection changes.
- Build and test after each implementation milestone.

## Change Management

- Implement only the requested functionality.
- Do not expand the scope without approval.
- Preserve existing functionality.
- Review requirements before modifying code.
- Summarize changes and outstanding issues.
- Do not commit or push changes automatically.

