# Phase 2A.4 — Persistent bottom navigation

Prerequisite: Phase 2A.3 integrated and the mobile diary from Phase 2A.2.

This is a targeted source overlay. Review local differences before replacing files; it was prepared against the distributed Phase 2A.2/2A.3 files, not your local checkout. It does not modify backend ports, authentication, account eligibility or database schemas.

- AuthenticatedHome owns a single Scaffold and NavigationBar. Nutrition is embedded in the body using a lazily mounted IndexedStack, not Navigator.push. All five tabs remain visible. The old `openNutrition` constructor parameter is retained solely for compatibility with the existing AccountScreen; the dashboard never calls it. The standalone NutritionScreen is still available from the account/preferences route.
- Diary selection/date and scroll state persist during tab switches. Returning to Today reloads server totals. Log food and View nutrition history select Nutrition directly.
- The shared nutrition API and current session remain authoritative. A 401/403 or AccountFailure in the embedded diary calls the existing account access-loss handler; no eligibility changes.
- Tab switching is temporarily prevented while a read/write is in progress or an uncertain write still needs resolution. This preserves retry IDs and avoids overlapping session refreshes. Modal edit/food/date dialogs are unchanged; a dialog temporarily covers the interface as expected.
- Tests: changed the previous dashboard route test into an embedded-tab regression test, including selected date preservation and refreshed Today totals; added an access-denial test through the Log food shortcut. Tests must be run using your installed Flutter SDK.

## Install
From the repository root, extract the archive to a temporary directory, review the differences, and copy the three files to their respective locations. Copy this document to docs/development. Do not overwrite local changes you want to retain. Run `dart format lib test`, `flutter analyze`, `flutter test` under apps/mobile-flutter. Relaunch the app with API_BASE_URL=http://127.0.0.1:8082 and the existing OIDC issuer. No new dependencies.

## Manual acceptance
1. Sign in to the existing eligible local test account.
2. Tap Nutrition. Five bottom tabs remain visible and Nutrition is selected. No back arrow is required.
3. Select yesterday; switch to Workout and back to Nutrition; yesterday is preserved.
4. Log a food on today's date; switch to Today; the updated server totals appear.
5. From Progress, tap View nutrition history; Nutrition is selected without pushing a full-screen route.
6. Check light/dark mode and sign-out. An expired session or lost eligibility in the diary returns control to the existing account guard.
7. Simulate a failed write; retry or refresh before switching tabs. No duplicate entry should be created by retry.

No runtime build or test execution was possible in the packaging environment. Review and validate the source in your Mac checkout before committing.
