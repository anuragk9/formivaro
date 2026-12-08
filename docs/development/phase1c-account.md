# Phase 1C — local mobile account integration

Apply patch after Phase 1A/B. Does not overwrite the Material migration or Panel fix. Run from root:

```sh
cd apps/mobile-flutter
flutter pub add flutter_appauth
cd ../..
python3 scripts/setup-mobile-account.py
cd apps/mobile-flutter
dart format lib test
flutter analyze
flutter test
```

Import `infrastructure/keycloak/formivaro-mobile.json` in the existing formivaro realm (Clients > Import client). Do not delete volumes. It is a public PKCE client, with exact native callback and the existing API audience. The development realm still disallows public self-registration; use a manually created disposable user. Start backend after V3 migration and launch on the iPhone simulator with `--dart-define=OIDC_ISSUER_URI=http://localhost:8081/realms/formivaro --dart-define=API_BASE_URL=http://127.0.0.1:8082`. Android callback setup is included; Android emulator networking requires `adb reverse tcp:8081 tcp:8081` and `adb reverse tcp:8082 tcp:8082`, not a different issuer. Verify exact issuer from discovery. HTTP permitted by the Dart client only in debug on loopback; production requires HTTPS and trusted certificates. Use test accounts only. No real fitness records or images. Native browser integration has not been executed.

Existing welcome test checks the Account sign-in title; it opens this route without invoking platform channels. Test the browser login manually: login, save, sign out locally, re-login, confirm values reload; verify second test user sees no saved values. Access tokens are in memory only; no refresh/revoke or federated logout yet; login prompts for credentials each time. Leaving screen drops token. This is not production session management, registration or an adult verification implementation. Basic preference data is persisted separately from the preview dashboard and does not unlock fitness features. V3 uses one row per authenticated user and last successful write wins. No public signup or health records until approval and implementation of eligibility/privacy policy. No ads, subscriptions or gym modules.

Backend tests: `mvn clean test` with Docker and JDK21. New PostgreSQL test verifies persistence, subject isolation, invalid duplicate days and no adult verification escalation. Existing API routes remain denied except explicit methods. `GET /api/v1/me/preferences` returns 204 for no row; `PUT` requires goal, experience, equipment, days (Mon=0, Sun=6, unique), durationMinutes (15..90 in multiples of 15), adultAttested=true. Returns saved preferences. No client-supplied user ID.
