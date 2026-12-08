# Phase 2A.2 — Signed-in Flutter nutrition diary

Prerequisites: Phase 1D session overlay and Phase 2A nutrition backend, backend port 8082, passing previous tests. Existing local code has not been inspected remotely. Use a clean feature branch; preserve Material UI and existing Panel correction.

## Install

From repo root, extract the ZIP into a temporary directory. Copy the two new lib/src files, one new test, this document, and scripts/connect-nutrition-ui.py. Check integration anchors using `python3 scripts/connect-nutrition-ui.py --check` then run without `--check`. Script modifies only account_screen.dart, and refuses unexpected source. It is idempotent when its marker exists. Use `flutter pub add timezone` from apps/mobile-flutter. Run `dart format lib test`, `flutter analyze`, `flutter test`.

## Runtime

Start postgres/keycloak and backend, verify port 8082 and Flyway V4. Run Flutter with API_BASE_URL=http://127.0.0.1:8082 and OIDC_ISSUER_URI=http://localhost:8081/realms/formivaro. Sign in using an existing local disposable account. Open nutrition diary from Account screen (button enabled only when backend returns adultVerified=true). Account screen is the parent route; its existing AccountSession is shared, not cloned. Preview dashboard remains separate. No external image API, monetisation, gym features or nutrition target calculation added.

## Eligibility and testing

Self-attestation is NOT adult verification. For normal accounts the button stays disabled until the verification policy is implemented. Backend enforces access regardless of the client. For end-to-end local testing only, use a synthetic verified-adult fixture; never modify real users' eligibility or production records. In local Keycloak create a disposable user, provision it by logging in, then obtain its exact Keycloak User ID from the admin console. In the local database, `docker compose exec postgres psql -U formivaro -d formivaro`, set a psql variable using `\set subject 'ACTUAL-DISPOSABLE-KEYCLOAK-USER-ID'`. Verify exactly one row with `select u.id,u.status,u.adult_verified_at from identity.user_account u join identity.identity_subject s on s.user_id=u.id where s.issuer='http://localhost:8081/realms/formivaro' and s.subject=:'subject';`. Only if it is the intended synthetic account, use `update identity.user_account u set adult_verified_at=now() from identity.identity_subject s where s.user_id=u.id and s.issuer='http://localhost:8081/realms/formivaro' and s.subject=:'subject' and u.status='ACTIVE' returning u.id;`. Sign out and sign back in to reload profile. Reset the synthetic fixture afterwards using the same filtered update with adult_verified_at=null. This is not an application verification feature.

## Smoke test

1. Open signed-in nutrition diary. Ensure date uses account time zone (default UTC).
2. Create a synthetic food label: per 100g, 200 kcal, protein 10g, carbs 30g, fat 4g. No invented real food reference.
3. Add 150g at Lunch; server should return 300 kcal, 15g protein, 45g carbs, 6g fat. Change to 200g; 400 kcal. Delete; zero when no other entries. Check previous date. Relaunch and verify any remaining entry persists.
4. Use a second disposable account; it must not see the first account's records. Unverified account remains gated.
5. Network failure: retry the same pending UUID/version or explicitly refresh and reconcile. No persistent offline queue yet. Conflict requires refresh. 401/403 clear visible diary. No sensitive response payloads or tokens logged.

## Scope and checks

UI consumes all five existing APIs; uses server totals, account zone and optimistic version. Food labels are immutable and user-provided. New API unit tests use injected mock HTTP clients; they do not validate native UI rendering or server integration. New library timezone provides IANA date handling. Test native builds locally. No claim of compilation or live E2E validation in generated environment. Existing Flutter tests (including secure storage mock) remain unchanged.
