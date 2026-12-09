# Release 6 — Privacy and reusable meals (0.9.0)

## Install and verify
Run the installer from the clean Release 5.1 repository root, first with `--check`, then with `--apply` after reviewing changes. It replaces three Flutter files and inserts privacy access into the existing account screen; compare replacements against local changes. Health addon, exercise demos, dependencies, Keycloak settings and `.env` are untouched. Run Maven and Flutter tests, restart backend and app. Flyway migrates V9 to V10; do not reset data.

## Reusable meals
In Nutrition, log 1–20 foods in a meal, then select **Save as meal template**. Give it a name. **Use saved meal** in any meal section lists personal templates; confirm the date/meal and saved portions. Each replay generates new diary IDs; uncertain retry uses the original IDs and request body. Deleting a template does not modify the diary. Templates are immutable; create a new template for different portions. Maximum 100 active templates. A removed template retains an opaque ID/timestamp to prevent resurrection on retries. No nutrition values are invented. This is a meal template, not a recipe formulation calculator.

## Privacy APIs
- `GET /api/v1/me/privacy/export`: JSON attachment, Cache-Control no-store. Includes application profile, preferences, food labels, diary, favourites, goals, meal templates/items, workout sets, wellness. It includes all retained application history, not just the last year. Excludes Keycloak credentials and identity mapping, technical retry tombstones, health-platform records and provider-held information. Requires authenticated, provisioned ACTIVE or LOCKED account; no adult verification required. Mobile shows JSON and allows explicit clipboard copy; no export file cached by the app. For large histories, a paginated/streaming export and native share-to-file workflow are pending.
- `GET /api/v1/me/privacy/deletion`: reports account status, even DELETING.
- `POST /api/v1/me/privacy/deletion`: body `{"confirmation":"DELETE"}`. Immediate transactional deletion of application fitness/profile data and transition to DELETING. Repeated calls return same state. Account and identity mapping remain as a restricted tombstone until Keycloak cleanup. All fitness access and provisioning are blocked by status. Do not use a real account to test this irreversible operation.

## Deletion operator runbook — LOCAL DEVELOPMENT ONLY
1. Test with two disposable synthetic accounts. Use the in-app export before deletion if needed. Confirm DELETE and verify application records removed; other account remains unchanged. Verify status is DELETING and app returns to sign-in.
2. Operator checks pending records via `select u.id, s.issuer, s.subject, u.deletion_started_at from identity.user_account u join identity.identity_subject s on s.user_id=u.id where u.status='DELETING';` in the correct database. Treat this output as private; do not log or paste publicly.
3. In the exact configured Keycloak realm, verify the subject maps to the intended disposable user, revoke sessions and delete that Keycloak user. Never use email or display name as the identity mapping. Do not delete the realm or other users. Keep the application tombstone until every issued access token is expired; otherwise an old token may recreate an account. No automatic admin credential is shipped.
4. Verify identity cleanup, then record status DELETED (with the precise UUID and DELETING filter). Do not remove the tombstone until token expiry and backup restoration safeguards are established. Production needs an automated retryable outbox/admin service with scoped credentials, backup/provider deletion procedures, an appropriate limited tombstone retention policy, external deletion request URL and user-visible completion receipt. This implementation is not full production deletion compliance.

## Launch gates (not yet implemented or verified)
- Adult eligibility policy and actual verification provider; no manual SQL verification for real users.
- Production HTTPS, non-local issuer/audience, Keycloak registration/MFA/revocation, least privilege, rotated secrets and isolated database. Never commit `.env`.
- Backup/restore exercise and deletion-aware backup expiration. History is currently time-windowed in API reads; physical one-year retention job is still pending.
- Review provider terms, consent, health permissions, privacy policy, data safety forms; disable Gemini in production until reviewed. Native health device tests and Android build tooling validation.
- Durable per-user quota, export size limits/streaming, monitoring without health data or token logs, offline retry durability, notifications, release signing and physical device test matrix. These are blockers for public launch.
- Apple in-app account deletion: https://developer.apple.com/help/app-review/guideline-reference/5-1-1-account-deletion/
- Google Play external deletion URL and user data policy: https://support.google.com/googleplay/android-developer/answer/13327111

## Tests
`PrivacyTemplatesPostgresTest` exercises V9→V10 migration, ownership, retry, delete tombstones, exports, account purge and unverified privacy access. `release6_api_test.dart` tests API request/response shapes. Run Docker-backed Maven suite and Flutter analyzer/tests locally. Verify real UI including unverified preferences, Profile, export, and deletion of a disposable account.
