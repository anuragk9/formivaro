# Phase 2A — personal nutrition diary (backend increment)

This patch extends Phase 1C/1D without editing Flutter, credentials, application.yml or native settings. The backend runs on the user's existing port 8082. It does not introduce ads, subscriptions, payments, gym routes, vendor API calls or AI inference.

## Scope and invariants

- Only an active, provisioned account with verified adult eligibility can access nutrition. Self-attestation from Phase 1C is **not** verification. `FitnessAccountAccess` exposes a public identity module boundary, locks the account row inside the caller's transaction, and resolves the owner from JWT issuer/subject. No client-supplied user ID is accepted.
- V4 creates user-owned immutable food label records and diary entries. Composite foreign keys prevent referencing another user's food. All queries filter by owner. Database RLS and a non-owner runtime DB role are still release gates, not implemented here.
- Manual catalogue only: users enter nutrition per 100 g from their label or other known source. No generic nutrition seed data and no claim of verified nutrients. `USER_PROVIDED` marks provenance. To correct a food, create another UUID; old diary entries retain the original label. Food edit/delete, favourites, public catalogue, and full export/deletion flow remain pending.
- The client generates UUIDs once and reuses them on retries. PUT food creation is immutable/idempotent. PUT diary entry without expectedVersion creates a new item, or returns the same-state item on retry. For edits send the current version; changed data with stale version returns 409. Same-state retries never increment version. DELETE requires expectedVersion; repeat deletion returns 204. A tombstone retains opaque owner/entry IDs and deletion time to block replay. Tombstone cleanup and older-record retention/export policy remain release gates; no automatic deletion in V4. Full offline sync is not implemented.
- Date is the user-selected diary day (ISO yyyy-MM-dd). The permitted range is from the account's current local date minus one year plus one day, through today, inclusive. Account timezone currently defaults to UTC; profile timezone settings are still pending. Older data stays stored but isn't exposed by these endpoints. Not a yearly aggregate report. No automatic archive job.
- Quantities are grams, nutrients are grams and kcal; no binary floating-point arithmetic in backend. Server calculates each item's nutrients from immutable per-100g values, rounds to two decimal places, then sums rounded item values so totals match item displays. Zero-calorie label allowed; positive portion required. No target recommendations, health claims or automatic AI logging.

## Apply and validate

Use a clean feature branch from the merged authentication branch (or branch from its committed tip if the merge has not occurred). Do not reapply earlier patches. Run `git apply --check` first. After applying, check all new files using `git status --untracked-files=all` and stage them explicitly. Run Java 21 `mvn -B clean test` with Docker running. Testcontainers uses a disposable PostgreSQL 17 instance and runs V1–V3, then upgrades to V4. Existing local database volumes must not be deleted. Stop old backend before restarting with `bash scripts/start-backend.sh`. Check `http://localhost:8082/api/v1/status` and verify Flyway V4. The status version becomes 0.3.0.

## API examples (synthetic test data only)

All operations require a bearer access token for `formivaro-api`. Do not paste tokens into chat or commit them. Use an authenticated client and a provisioned verified test fixture. The integration tests set `adult_verified_at` only on synthetic users inside their disposable PostgreSQL container. There is intentionally no public API or production bypass for adult verification; existing self-attested accounts will get 403 until a verification policy is implemented. An unauthenticated request gets 401.

1. PUT `/api/v1/me/nutrition/foods/6a6c2753-35b7-4afa-8f2c-9ca783ea0b00` with:

```json
{"name":"Synthetic label","kcalPer100g":200,"proteinPer100g":10,"carbsPer100g":30,"fatPer100g":4}
```

2. GET `/api/v1/me/nutrition/foods?q=synthetic&limit=30&offset=0`.
3. PUT `/api/v1/me/nutrition/entries/5f86a4b0-20a1-42fc-a0c7-b6ef988f071f` (replace date with the account's current local date):

```json
{"foodId":"6a6c2753-35b7-4afa-8f2c-9ca783ea0b00","date":"2026-12-08","meal":"LUNCH","grams":150,"expectedVersion":null}
```

Result: 300 kcal, 15 g protein, 45 g carbs, 6 g fat, version 0. Repeat the exact PUT: one entry only. Edit grams to 100 with `expectedVersion:0`: version 1 and 200 kcal. GET `/api/v1/me/nutrition/days/2026-12-08` shows the entries and totals. DELETE `/api/v1/me/nutrition/entries/5f86a4b0-20a1-42fc-a0c7-b6ef988f071f?expectedVersion=1` returns 204.

## Outstanding work

The Flutter dashboard remains a labelled sample preview. Next: real authenticated nutrition screens using these APIs, a public nutrition source adapter (licensing/coverage/limits reviewed before production), and provider-agnostic photo recognition with review/confirm. Adult eligibility policy, privacy/export/deletion, secure mobile persistence/offline sync, rate limits and RLS still need implementation and verification before real-user release. No user images leave the app in this increment. No production provider or spending has been chosen.
