# Release 5 — Guided workouts and faster food logging

Requires installed Release 4 (V8), including Release 3 workout and Phase 2B nutrition features. No new dependencies, provider accounts or platform capabilities. The installer replaces three Flutter sources (nutrition API, nutrition screen, workout screen), adds the schematic movement widget and tests, and applies the backend patch. It does not replace authenticated_home.dart, device_activity.dart, native configurations, .env, or previous migrations. Review replacement files for any custom local changes before installing.

## Features

- 16 text-based exercises, four original schematic movement demos (chair sit-to-stand, wall push-up, glute bridge, dumbbell curl). Play/pause; reduced motion shows a static position. Not trainer-reviewed or a precise technique tutorial.
- Guided workout for today's non-empty plan: sequential exercises and sets, actual reps/load confirmation, rest timer, skip/end. Advance only after the API confirms the stable-ID set write. Restarting the app loses guide state; confirmed sets persist. Pending retries are in memory, not durable offline storage. Existing standalone set logging remains.
- Favourite personal foods: star in Saved foods; separate searchable Favourites tab. Imported Indian and USDA foods become eligible once saved in the personal catalogue. Owner-scoped, duplicate-safe writes.
- Optional calorie reference: set, edit, clear on Nutrition. User-entered, not a calculated or medically recommended target; no default. A version check protects updates. The current reference is returned with each diary day; it is not a historical goal timeline. Numeric bounds are storage bounds, not health advice.
- Build meal: choose and confirm portions individually, review the list, save 1–20 entries together. One transaction, immutable retry IDs, server calculations, no partial writes. Draft cancellation does not save diary entries; imported catalogue foods may remain. Photo scanner still reviews each suggestion separately.

## Installation

From repository root with a clean Git tree, run `python3 /path/to/release/install-release5.py --check` then `--apply`. Review `git diff` (including new files), run `mvn -B clean test` in services/backend-spring-boot, restart with scripts/start-backend.sh. Flyway V9 is additive, expected service version 0.8.0. Run `dart format lib test`, `flutter analyze`, `flutter test` in apps/mobile-flutter, then full restart using existing port 8082/Keycloak configuration. Do not reset database volumes. Keep prior health add-on enabled if installed.

## API changes

All endpoints under /api/v1/me/nutrition, authenticated verified adult only. GET /favorites returns personal food UUIDs. PUT and DELETE /favorites/{id} return 204. GET /favorite-foods?q=&offset=0 returns paginated personal labels. GET /goal returns {kcal,version}; null and -1 if never set. PUT /goal accepts {kcal,expectedVersion}; DELETE /goal?expectedVersion=... clears, retaining version history. POST /batch accepts an array of 1–20 {id,entry} objects (existing EntryInput, expectedVersion null). Atomic all-or-nothing; repeated unchanged UUIDs are idempotent. Existing GET /days/{date} adds goalKcal and goalVersion. No new external API requests except when user chooses existing catalogue search/import.

## Validation

New Testcontainers tests cover favourite/account isolation, optional reference versions, atomic rollback and duplicate-safe batch. Flutter mock tests cover favourite methods, goal update/clear and batch replay. Run all existing tests too. Manually test guide advancement, retries, rest, skip/end, demo play/pause, reduced motion, multi-food confirmation, date change, goals, favourites, and existing health/navigation. Actual Maven and Flutter builds must be run locally. No production readiness claim.

## Deferred

Trainer-reviewed animations for remaining exercises, durable workout sessions, reusable recipe templates with serving/yield calculations, native notifications, and bulk photo suggestion review. Production adult eligibility, deletion/export, durable quotas and offline synchronisation remain required before launch.
