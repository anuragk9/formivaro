# Release 6.1 — Backend hardening (0.9.1)

## Installation
Apply `Formivaro_Release6_1_Backend_Hardening.patch` to the Release 6 working tree after committing local changes. First `git apply --check`, then `git apply`. It does not change Flutter, native platform files, application.yml (including port 8082), `.env`, credentials, or existing Flyway migrations. Stop and restart backend after `mvn -B clean test`; Flyway applies V11 automatically. Do not reset data. Run `python3 scripts/test-local-account-deletion.py` for mocked operator tests. Check `/api/v1/status` returns version 0.9.1.

## Scanner quota
The old in-memory 20/day counter is replaced with transactional UTC-day counters in PostgreSQL, shared by all processes using that database. After image validation and sanitization, immediately before provider I/O, the controller reserves one global and one authenticated owner attempt in a transaction; it rechecks adult eligibility. If either cap is reached, HTTP 429 is returned and both changes roll back. Failed provider calls count; invalid images do not. Per-process concurrency semaphore remains (not a distributed concurrency limit). Account deletion clears personal quota records, but the anonymous global spend counter is retained. No user identifiers are sent to the provider. Defaults: 20 global attempts/day, 5 per user/day, adjustable with environment variables `FORMIVARO_SCAN_GLOBAL_DAILY_LIMIT` and `FORMIVARO_SCAN_USER_DAILY_LIMIT`; both must be positive, global <= 10,000 and user <= global. A provider-side spending cap is still required; this counts requests, not monetary cost. The scanner remains disabled by default. Production photos remain prohibited until privacy/provider approval. USDA throttling remains in-memory.

## Optional one-year retention
Disabled by default. First run the read-only preview against a disposable development database from repo root:

```sh
docker compose exec -T postgres psql -X -U formivaro -d formivaro < scripts/preview-retention.sql
```

After reviewing the policy, backup/restore plan, and aggregate counts, test using synthetic data only. Set `FORMIVARO_RETENTION_ENABLED=true` in local `.env`, restart. Initial delay 60 seconds, then fixed delay 1 hour; at most 25 accounts per run. Uses account-local date minus one year inclusive, matching the current API date window. Per-account transaction with `FOR UPDATE SKIP LOCKED` serializes with fitness writes and privacy export/delete. Expired diary and workout IDs become opaque retry tombstones; wellness daily records are removed. Reusable food labels, favourites, meal templates, calorie references, preferences, identity and account records are preserved. Quota rows more than seven UTC days old are also purged when the job runs. Disabling the job stops future purges, but cannot restore already deleted data. Physical backup expiry, tombstone expiration, production data retention disclosures, and large-scale job performance are not resolved. Do not turn this on for real accounts before approving policy. A backlog may take multiple runs.

## Local Keycloak deletion helper
This is an operator tool for the original Docker-only localhost installation, not a production background worker. It supports a single identity per pending application account; refuses non-local issuers, non-UUID subjects, active accounts and mappings with multiple identities. It never deletes an account that has not already requested in-app deletion. Use a disposable test account only. Obtain its application UUID after its deletion request:

```sql
SELECT u.id, u.deletion_started_at FROM identity.user_account u WHERE u.status='DELETING';
```

Preview `python3 scripts/complete-local-account-deletion.py --account APP_UUID`. Check the displayed exact subject and issuer in the admin console. No writes occur in preview. To test the actual cleanup, first create a dedicated confidential local Keycloak client (e.g. `formivaro-local-cleanup`), enable service accounts and grant only the needed realm-scoped user-management permissions (in the test realm, `realm-management` `manage-users`; use finer user scoping where supported). Do not grant realm-admin, master realm privileges or reuse the mobile client. Store its secret privately. Then run:

```sh
python3 scripts/complete-local-account-deletion.py --account APP_UUID --client-id formivaro-local-cleanup --apply
```

Type the exact confirmation and enter the secret at the hidden prompt. The tool checks the exact local issuer via OIDC discovery, confirms the target ID, revokes sessions, deletes the user, verifies the GET returns 404, then conditionally marks the same pending account DELETED in PostgreSQL. No secrets go into shell arguments, logs or files. The identity tombstone remains to block old tokens. If interrupted after identity deletion but before DB completion, independently verify the exact subject is absent in the same local realm, then rerun with `--already-absent`. Ambiguous errors leave the account DELETING. A scoped credential, local Docker stack and real admin endpoint permissions must be tested before relying on the tool. Disable/delete the temporary cleanup client after testing. References: https://www.keycloak.org/docs-api/latest/rest-api/index.html and https://www.keycloak.org/docs/latest/server_admin/ .

## Public launch gates still open
- Production adult eligibility process: self-attestation is not verified adulthood; do not bypass or populate real accounts manually. Approve verification method, data minimization, and policies before deployment.
- Production automated, retryable identity deletion with least-privilege credentials and user-visible receipt; external deletion request URL, backup/provider cleanup, retention and legal/privacy review. Local helper is not production compliance.
- Opt-in native reminders with quiet hours; persistent offline mutation queue and conflict handling; dedicated My meals management UI; health native permission and device tests; accessible and trainer-reviewed exercise demonstrations; production scanner privacy/budget review.
- Production host, HTTPS, exact public issuer/audience, Keycloak admin isolation, private Postgres, secret management, backups/restore test, resource limits, monitoring without health data/tokens, provider quotas, rate limit for export, and release signing/store privacy forms. No infrastructure is provisioned or paid service authorised.

## Validation
New tests exercise migration through V11, personal and global quotas, rollback, blocked unverified account, retention cutoff and preserved templates, quota purge on deletion, and mocked Keycloak cleanup responses. Run the actual Docker-backed Maven suite and a smoke test locally. Java syntax parsing and patch application are not substitutes for full compilation and runtime tests.
