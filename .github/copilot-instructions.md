# WAF Manager - Development Instructions

## Application Overview

WAF Manager is a minimalist, unofficial native iOS
application for managing Imperva Cloud WAF.

The application exclusively supports Imperva Cloud WAF.

Do not introduce abstractions intended to support
additional WAF providers.

Prioritize simplicity, security, reliability,
maintainability and operational usability.

## Technology

- Use Swift and SwiftUI.
- Use native Apple frameworks.
- Use URLSession for HTTP communication.
- Use Codable for JSON serialization.
- Use Keychain Services for credential storage.
- Use UserDefaults for non-sensitive preferences.
- Use Swift Testing for unit tests.
- Use XCTest for UI tests.
- Do not introduce third-party dependencies without
  approval.

## Architecture

- Separate views, models, services and API clients.
- Keep business logic outside SwiftUI views.
- Centralize Imperva API communication.
- Centralize credential management.
- Use dependency injection to support unit testing.
- Use async/await for asynchronous operations.
- Avoid unnecessary abstraction and complexity.
- Do not introduce generic WAF provider interfaces.
- Use Imperva-specific API models and terminology.
- Create reusable components when functionality is
  shared across application screens.

## Imperva API Integration

- Use documented Imperva Cloud WAF APIs.
- Do not invent undocumented API endpoints.
- Verify endpoint paths, HTTP methods, parameters,
  authentication and response structures against
  official Imperva documentation.
- Handle API pagination.
- Handle HTTP and application-level API errors.
- Respect documented API rate limits.
- Centralize API authentication.
- Use the active connection for application API calls.
- Allow explicitly selected credentials for connection
  testing without changing the active connection.
- Do not automatically retry configuration-changing
  requests without determining their outcome.
- Verify successful configuration changes by reading
  back the resulting configuration.

## Credential Management

- Assign each configured connection a unique UUID.
- Store connection names and identifiers in UserDefaults.
- Store API IDs and API keys in the iOS Keychain.
- Store the active connection UUID in UserDefaults.
- Display API IDs in the user interface.
- Never display an existing API key, including in a
  masked or prepopulated field.
- Use SecureField when entering new API keys.
- Make credential replacement an explicit action.
- Validate replacement credentials before overwriting
  existing credentials.
- Require confirmation before deleting credentials.
- Never hardcode credentials.

## Active Connection Management

- Allow no more than one active connection.
- Automatically activate a connection when it is the
  only configured connection.
- Preserve the active connection when additional
  connections are added.
- Allow explicit activation from both the API Keys
  list and individual management screens.
- Selecting Accounts activates the selected
  connection and navigates to its accounts.
- Managing or testing a connection must not activate it.
- Restore the active connection on application startup.
- When deleting the active connection, automatically
  activate the remaining connection if only one exists.
- When deleting the active connection and multiple
  connections remain, clear the active selection.
- When no connections exist, clear the active selection.
- Reset account and site navigation when the active
  connection changes.
- Clear data associated with the previous connection.
- Cancel outstanding requests where possible.
- Discard responses associated with a previous
  connection or credential generation.

## Security Requirements

- Never store API keys in UserDefaults.
- Use kSecAttrAccessibleWhenUnlockedThisDeviceOnly
  for Keychain credential storage.
- Never log credentials, authentication data or
  unredacted sensitive responses.
- Require HTTPS with standard certificate validation.
- Do not bypass App Transport Security.
- Do not expose credentials through error messages.
- Validate all user inputs.
- Prevent data from one connection appearing under
  another connection.
- Never include actual credentials in test fixtures.
- Do not commit secrets or environment-specific
  production information.
- Require explicit confirmation before submitting
  destructive or security-sensitive changes.
- Do not treat cancellation of a network request as
  proof that a server-side change was cancelled.

## User Interface

- Follow Apple Human Interface Guidelines.
- Support light and dark appearance.
- Use standard SwiftUI controls.
- Maintain a minimalist interface.
- Support accessibility and Dynamic Type.
- Use a common navigation banner.
- Display WAF Manager on the top left.
- Display API Keys on the top right.
- WAF Manager links to the active connection's accounts.
- API Keys links to credential management.
- Provide clickable navigation breadcrumbs.
- Display the active connection name in the breadcrumbs
  when navigating account and site information.
- Clearly identify the active connection.
- Provide loading, empty and error states.
- Do not introduce dashboards or unrelated features
  unless explicitly requested.

## Code Quality

- Follow Swift API Design Guidelines.
- Use meaningful names.
- Avoid force unwrapping optionals.
- Document public interfaces and non-obvious logic.
- Keep functions focused on a single responsibility.
- Handle errors explicitly.
- Remove unused code and imports.
- Prefer simple implementations over premature
  optimization.

## Testing

- Include unit tests for business logic.
- Mock network communication.
- Mock credential storage where appropriate.
- Test successful and unsuccessful operations.
- Test active connection state transitions.
- Test credential replacement and deletion.
- Test API pagination.
- Test stale responses after connection changes.
- Test HTTP and Imperva application-level errors.
- Build and test after each implementation milestone.

## Change Management

- Implement only the requested functionality.
- Do not expand the scope without approval.
- Preserve existing functionality.
- Review requirements before modifying code.
- Summarize changes and outstanding issues.
- Do not commit or push changes automatically.

## Project Documentation

The following documents define the application:

- README.md: Project overview and development setup.
- docs/requirements.md: Functional and security
  requirements.
- docs/architecture.md: Application architecture
  and design decisions.
- docs/imperva-api-reference.md: Verified Imperva
  API specifications.
- docs/roadmap.md: Release scope and milestones.

Before implementing changes:

- Review the applicable project documentation.
- Identify the requirements being implemented.
- Ensure the requested functionality is within
  the current release scope.
- Report conflicts between requirements,
  architecture and existing implementation.

After implementing changes:

- Update documentation affected by the changes.
- Update the implementation status of applicable
  requirements.
- Do not mark requirements complete unless they
  have been implemented and tested.
- Do not change requirements or expand release
  scope without approval.

## Protected Functionality

The existing Accounts and Subaccounts screen is
approved and must not be modified without explicit
authorization.

Protected functionality includes:

- Account and subaccount discovery.
- Account and subaccount ordering.
- Account hierarchy presentation.
- Account indentation and spacing.
- Account row appearance.
- Expand and collapse functionality.
- Account searching.
- Account selection and navigation.

Do not modify AccountsView or account-specific
components unless the requested task explicitly
requires those changes.

Do not make incidental changes to protected
functionality while implementing other features.

Changes to shared components must preserve the
appearance and behavior of protected screens unless
a specific shared-component change is authorized.

If a protected component requires modification,
stop and explain the required change before
modifying it.

Before completing any implementation task:

- Review the Git diff.
- Identify all modified files.
- Verify protected functionality was not modified.
- Report any changes outside the requested scope.

Do not perform unsolicited refactoring, formatting,
renaming, architectural changes or UI redesigns.

Treat existing working functionality as approved
unless explicitly identified as requiring changes.
