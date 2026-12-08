# Phase 2A.3 — Authenticated home and onboarding navigation

## Prerequisites
Phase 1D and 2A.2 are installed, previous tests pass, backend on 8082. Commit the current working tree before applying. This is a mobile-only increment; no schema changes or dependencies.

Copy the new Dart source/test and installer into the repository. Run `python3 scripts/connect-authenticated-home.py --check`, review the diff, then run it without `--check`. It checks all anchors before writing, and detects repeat runs. The script modifies main.dart, account_screen.dart and the original preview widget test entry point. Preview tests explicitly opt into PreviewRoot; default app startup is authenticated. Keep the secure storage mock previously added to the preview tests. No local Material Panel fix is overwritten.

## Behaviour
- Default launch opens the account root and attempts restoration if a session was remembered. Login continues in Keycloak via PKCE.
- Server verified adults with saved preferences proceed to the authenticated home. Missing preferences remain in onboarding. Self-attestation never sets verified eligibility. Unverified users remain restricted.
- After successful save, the eligible account gets a confirmation snackbar and home. Preferences may be edited from Profile or discarded by reloading server values.
- Today fetches actual daily nutrition totals for the account time zone. Errors are not shown as zero. The Nutrition destination opens the existing full-screen diary; back returns to the dashboard and refreshes totals. The five-tab bar is not persistent while the diary is open (the existing diary protects pending writes and navigation).
- Workout and Progress show saved preferences / clear pending labels; no fabricated exercise or health records. Profile supports theme switching (in memory) and existing sign-out. The original sample preview is not the default launch path.
- Summary loads and diary navigation are serialized to avoid concurrent token refresh in the existing session manager. 401/403 on the summary removes the account UI and clears the device session.

## Validation on Mac
`flutter analyze`, `flutter test`, launch on iPhone simulator using API_BASE_URL=http://127.0.0.1:8082 and OIDC_ISSUER_URI=http://localhost:8081/realms/formivaro. Verify first-time verified test account -> save -> dashboard; returning remembered verified test account -> home; unverified account -> restricted; nutrition navigation and updated totals after return; profile edit and discard; sign out and account isolation. Use disposable local fixtures only. Adult verification for production remains unresolved. Do not update real users directly in the database.

This archive was checked against reconstructed source, not the live repository. Flutter runtime and tests require local execution. No new backend APIs or providers included.
