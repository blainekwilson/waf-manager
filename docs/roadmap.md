# WAF Manager Roadmap

See also: [README.md](../README.md),
[requirements.md](requirements.md),
[architecture.md](architecture.md)

## 0.1.0-alpha.1 — Initial UI

Status: **Completed**

- Basic SwiftUI application.
- Navigation banner and breadcrumbs.
- API key management screens.
- In-memory connection management.
- Mock accounts and subaccounts.
- Initial unit tests.

## 0.1.0-alpha.2 — Credential Management

Status: **Completed**

- Secure iOS Keychain integration.
- Persistent connection metadata.
- Active connection persistence.
- Credential management tests.

## 0.1.0-alpha.3 — Imperva API Integration

Status: **Implemented**

- Imperva API client.
- Live connection validation.
- Account and subaccount discovery.
- Account pagination.
- HTTP and Imperva error handling.
- Connection isolation.
- Automated API tests.

## 0.1.0 — Application Foundation

Status: **Implemented; final release review pending**

- Credential management.
- Account and subaccount navigation.
- Application security controls.
- Unit and UI testing infrastructure.

## 0.2.0 — Site Discovery

Status: **Completed**

- Live site discovery.
- Sequential API pagination.
- In-memory site caching.
- Search by domain name or site ID.
- Pull-to-refresh.
- Site Management navigation.
- Read-only Data Center configuration.
- Origin server discovery.

## 0.3.0 — Origin Management

Status: **Functionally complete**

- Data Center editing interface.
- SINGLE_SERVER and SINGLE_DC modes.
- Origin Server 1 address editing.
- Add, edit, and remove Origin Server 2.
- Input validation.
- Configuration change confirmation.
- Imperva configuration PUT operation.
- Pre-update configuration comparison.
- Post-update configuration retrieval and verification.
- Origin management unit tests.

Configuration changes have been successfully performed
against a live Imperva environment.

Additional edge-case and failure-path verification
may still be warranted before public release.

## 1.0.0 — Public Release

Status: **In preparation**

Remaining tasks:

- Complete source code and Git history security review.
- Verify the complete Xcode build and test suites.
- Review configuration update handling and limitations.
- Update README and project documentation.
- Add an open-source license.
- Verify .gitignore and remove development artifacts.
- Prepare the initial public GitHub release.

## Future Development

The application has met its original requirements.

No additional functionality is currently planned.

Future changes will be limited to defects, compatibility
issues, or new requirements if they arise.
