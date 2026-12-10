# Release 7A — Launch foundation (closed test candidate)

Install on top of Release 6.5 with the exercise_demo syntax fix, time-zone and reminder fixes already committed. Run from repository root. `python3 /path/to/pack/install-launch-candidate.py --check` and then `--apply` only if clean. Review `git diff` and new files; do not blindly stage secrets. The installer prepares all changed text in memory before applying. No DB migration, new dependency, or new API routes. Rebuild backend and Flutter. Run full Maven/Flutter test suites locally before deploying.

## Catalogue & media

102 unique stable IDs (60 retained + 42). New exercises are searchable and loggable. The conservative existing planner is unchanged; they are not automatically added to plans. Red primary/orange supporting muscle maps use broad regions, not muscle activation measurements. All written cues are developer-authored and need qualified trainer review. Existing 36 schematic motion diagrams remain; new exercises have no animation by default. New viewer accepts optional start/peak stills and previously supported licensed GIFs. A still is labelled as such; no unrelated motion is substituted.

Free stills: download official free ZIP from https://github.com/RepDB/exercise-dataset (review LICENSE-DATA.md, in-app use with visible attribution, no dataset redistribution, no generative AI). Extract it outside repo; ensure exercises.json and images/flat are present. Run from repo:

```
python3 scripts/import-reviewed-exercise-media.py /absolute/RepDB /absolute/review.csv --prepare
# Open CSV: compare suggested match with actual provider exercise, muscle group,
# equipment and visual poses; correct provider ID and mark approved YES only for exact matches.
python3 scripts/import-reviewed-exercise-media.py /absolute/RepDB /absolute/review.csv --check --accept-in-app-license
python3 scripts/import-reviewed-exercise-media.py /absolute/RepDB /absolute/review.csv --apply --accept-in-app-license
```

Rebuild Flutter. Unapproved matches are skipped. The local importer copies only reviewed WebP flat stills, not paid previews. Keep the media credit link visible in the release documentation and add a visible linked credit in the app About screen before distribution. Existing GIFs are not deleted. For a legitimately licensed commercial motion pack, supply your own matched `<id>.gif` and optional `<id>.webp` in `apps/mobile-flutter/assets/exercise_media/`, with manifest keyed by Formivaro ID: `{"barbell-bench-press":{"asset":"assets/exercise_media/barbell-bench-press.gif","poster":"assets/exercise_media/barbell-bench-press.webp","credit":"Your actual rights holder / licence attribution"}}`. Register directory under flutter.assets in pubspec. Do not use RepDB premium sample animations in production. Verify actual motion, equipment, licence rights, accessibility, and red muscles against trainer review. App retains separate red/orange muscle map; the media may not itself highlight red. No media bundled or paid service purchased.

## Shared UI

Theme wrapper updates surfaces, typography, navigation background and outlined controls on all tabs without replacing feature layouts, theme preferences or native integration. Original mark SVG in docs/branding is a design asset for icon and splash; it is not installed in platform assets. Full screen-by-screen redesign, custom branding installation, splash animation and accessibility auditing remain open.

## Secure meal recovery beta

Only for a remembered account on this device, the single new-food diary entry path reserves its exact UUID and payload in existing platform secure storage before the request. No tokens, photos or other health fields beyond the entry itself are persisted in this slot. If the app crashes or the request outcome is uncertain, restore the same signed-in account, open Nutrition > Recover pending food entry, then retry or discard. Same ID/body is replayed and the server validates eligibility/ownership/date. Check actual diary after discard (discard is not server deletion). A different confirmed entry cannot replace the slot. In-memory retry can still be used. Discarding the in-memory retry does not remove the durable slot; use the recovery button afterwards. Sign-out, re-login or invalidated session clears the slot together with saved credentials; check the server diary before repeating. Local claims only partition secure storage; not an authorization mechanism. Not available for bulk meals, edits, deletion, workouts, hydration, or full offline startup/search/history. No background replay, no cross-device sync. Full encrypted local DB, account lifecycle purge, conflict UX and recovery testing remain future gates. Test network interruption after choosing saved food and before final confirmation, app kill, reopen, repeat same ID, account switching, blocked/deleted account, quota and stale dates on disposable data only.

## Closed staging environment

See infrastructure/staging/README.md. No actual deployment was performed. Use synthetic data only until all privacy and security gates are closed. New environment uses separate PostgreSQL volumes, Keycloak start (not start-dev), HTTPS edge proxy; no public database, admin or actuator routes. No DNS, server or paid service has been created. Use reviewed current image tags/digests after security scan. A single VM is not high availability.
