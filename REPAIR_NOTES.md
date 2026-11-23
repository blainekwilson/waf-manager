# WAF Manager source repair — 2026-11-19

The uploaded project already contained the Data Center edit flow. This pass repaired identified defects without changing AccountsView.swift, its supporting account services, or SitesView.swift.

## Source fixes

- `WAFManagerTests/WAFManagerTests.swift`: removed an accidental leading `x` that prevented compilation.
- `WAFManager/Models/OriginServerEditor.swift`: removed main-actor isolation from pure draft value types so Swift 6 can synthesize Equatable and encode them correctly.
- `WAFManager/Models/ImpervaDataCentersUpdateModels.swift`: corresponding pure-value initialization adjustment.
- `WAFManager/Views/EditDataCenterView.swift`: explicitly reassigns `@State` after adding Origin Server 2, ensuring the UI sees the updated array.
- `WAFManager/Views/DataCenterView.swift`: the Edit button now displays a reason when a configuration is unsupported instead of being disabled without explanation. It remains blocked during an update.
- `README.md`: updated the status of the existing edit implementation and its unverified live PUT operation.

## Code already present in the uploaded project

- SINGLE_SERVER / SINGLE_DC selection and one/two-origin editing.
- Preservation of existing origin IDs and unrecognized JSON properties.
- Discard confirmation and update review.
- Preflight GET comparison, PUT, read-back GET and outcome verification.
- In-memory edit-session and active-connection safeguards.
- Tests for origin editing and request construction.

## Checks completed here

- Swift parser accepted all app, unit-test and UI-test Swift source after repairs.
- Pure configuration models compiled with Swift 6 on Linux using a temporary Glibc substitute for Darwin.
- An isolated executable test passed: changing SINGLE_SERVER to SINGLE_DC, adding/removing Origin 2, retaining origin 1's ID, retaining unknown JSON properties, and encoding the proposed JSON.
- AccountsView.swift and account-specific service/model files are unchanged from the uploaded archive.

## Required on your Mac before live updates

1. Open the project in Xcode; build (Command-B) and run tests (Command-U).
2. Verify the Edit screen on a **nonproduction** Imperva test site.
3. Check the exact PUT JSON schema and whether a `caid` parameter is required for your account/API version. The uploaded PUT code sends no `caid` and was not changed without reliable specification verification.
4. Compare the proposed request's writable properties with the official Imperva API definition. The app intentionally does not blindly send its GET DTO, but writable-field compatibility still requires verification.
5. Test mode switching, one/two-origin updates, cancellation, timeout, and read-back verification. Verify unrelated origin PoP, persistence and load-balancing settings do not change.
6. Do not use a production site until live PUT behavior and read-back verification are confirmed.

Limitations: Xcode and the iOS simulator cannot run in this environment. No live Imperva write was made. The `project.xcproj` format inside the submitted Xcode project is retained unchanged.
