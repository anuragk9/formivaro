# Formivaro — User-first release scope

**Revision:** 1.1 | **Date:** 7 December 2026 | **Type:** PRD/HLD/LLD scope amendment

This amendment supersedes conflicting launch-scope statements in PRD/HLD/LLD v1.0. It does not delete the long-term gym platform requirements. The user has confirmed the user-first, ad-free, subscription-free direction and permission to evaluate a public food-image API. Other additions below are proposed implementation scope, not new commercial commitments. No runtime code is changed by this document.

## 1. Product and release boundary

The initial Android/iOS product is a personal fitness and wellness companion for adults, independent of gym membership. English first, localisation-ready, light/dark themes. All released features available without payment. No advertising SDK, store billing SDK, checkout, membership upsells, subscription or paid AI entitlements. Usage caps, if needed, are operational safeguards rather than a commercial tier. Build and test the approved personal feature set before public launch; internal development increments are not separate commercial launches.

| Existing requirement | Revised disposition |
|---|---|
| NUT-01 photo and short video recognition | Photo first; short video remains a prior requirement; defer its implementation until after photo flow. Confirm whether short video is required at first public release. |
| NUT-02–06 nutrition review, tracking, suggestions, fallback | Keep; implement manual logging before image scan. |
| Workout questionnaire, weekly schedule, exercise animations | Keep; reviewed catalogue and deterministic planner before optional AI. |
| Activity targets, reminders, one-year history, export/delete | Keep; no punitive alerts; active calories distinct from resting energy. |
| GYM-01–09 and gym operations, trainer/class bookings | Future release. Preserve architecture options; no initial user dependency. |
| PAY-01–05 and MON-01–02 | No payments/subscriptions/ads at launch. Gym commerce and subscription policies to be reconsidered in later phases; do not assume ads will return. |
| White-label and teen access | Future, not in initial release. |

## 2. Proposed release features and acceptance tests

| ID | Capability | Acceptance criteria |
|---|---|---|
| UX-01 | Onboarding and identity | Login/create account, adult eligibility, optional profile measurements, goal and schedule; resume interrupted setup; do not require a gym; no medical promises. |
| UX-02 | Today dashboard | Show today's workout, logged meals, optional calorie and macro goals, activity, hydration, recent progress; honest missing-data states; quick logging; calories can be hidden. |
| NUT-07 | Manual food diary | Search foods, add portion/meal/time, create custom foods, favourite/reuse recent meals, edit/delete; totals recalculate, offline edits sync without duplication. |
| NUT-08 | Photo scan | Camera/gallery with explanation and consent; strip metadata and crop as appropriate; validated upload; provider result shows estimated items, quantities, uncertainties; corrections before save; manual fallback on failure or limit; no duplicate meals on retries. |
| NUT-09 | Food catalogue | Versioned sources and units, cooked/raw distinctions, source attribution; Indian meal coverage recommended; no fabricated nutrient values. |
| WRK-01+ | Weekly plan | Ask goal, experience, equipment, days, session duration, limitations; return valid days, sets/reps/time/rest, recovery and reviewed exercise IDs; explain when requested schedule is unsuitable; allow substitutions/rescheduling. |
| WRK-LOG | Workout player | Original/licensed looped exercise media, instructions, alternatives, set/rep/weight logging, rest timer, pause/resume and workout summary; no forced completion. |
| ACT-01+ | Activity and history | Manual workout/activity logging; optional HealthKit/Health Connect read permissions; distinguish estimated active burn and total energy; deduplicate sources; show last sync; no-data days not zero; rolling history up to one year. |
| WELL-01 | Hydration and body progress | Optional water, weight and measurement logs; progress trends without shaming; hide metrics; optional progress photos deferred unless secure media/consent approved. |
| NOT-01+ | Notifications | Opt-in local workout/water reminders; optional burn-goal reminder at chosen time, only on sufficiently fresh data and not on rest days; quiet hours and per-category disable controls; no exercise compensation advice. |
| PRIV-01+ | Privacy controls | Export own data, delete account/records, revoke health permissions, clear food photo policy; no ad SDK, no health data in analytics/logs, no routine third-party identity/health transfer. |

## 3. Navigation and UX proposal

Five bottom destinations: Today, Nutrition, Workout, Progress, Profile. A prominent Scan meal action on Today/Nutrition (not another independent tab). Onboarding → dashboard → quick log/scan → edit/confirm → totals; Workout → plan → exercise player → session summary; Progress → week/month/year filters. Use consistent design tokens, accessible type and contrast, scalable text, semantics, minimum touch targets (platform guidance), skeleton states, responsive layouts, reduced motion, native haptics where enabled, no blocking animations. Test small Android screens and iPhones. Aim for smooth 60 fps on representative hardware; profile rather than promise. Cache exercise media and recent data, preserve unsaved edits and show offline state. No fabricated statistics or placeholder values presented as real user data.

## 4. Food recognition provider strategy

Use a Spring Boot `FoodRecognitionProvider` port with a test fake and swappable HTTP adapters. Candidate: LogMeal specialised recognition (30-day trial, then paid); alternative Gemini image-capable API (free development quota on eligible models, synthetic test data only due to data use; paid service conditions require review for production); Calorie Mama as a second specialist benchmark. USDA FoodData Central is a public-domain nutrient lookup API, not arbitrary meal-photo recognition. Open Food Facts can support future barcode lookup with licence/attribution/rate-limit review. Evaluate Indian Food Composition Tables and reviewed Indian recipes only with appropriate reuse rights. Do not claim exact calories or hidden ingredients from a photograph.

Pipeline: authenticated client → private image upload with size/type limits → durable analysis job → provider adapter with timeouts, limited retry, circuit breaker and quota → normalised candidates → confirmed quantity + versioned nutrient source → meal log. Never send account identity, fitness goals, medical information or unrelated photos to the provider. Obtain disclosure/consent, review retention/deletion and commercial terms, keep keys on server and redact logs. Remove raw images after processing unless explicit storage policy and user choice allow retention; handle temporary storage and vendor copies in policy. Use synthetic/consented benchmark images, including multi-dish Indian meals, low light, mixed dishes and non-food. Compare item recognition, portion error, calorie error, latency, privacy and cost per successful scan. No production API selected, spending authorised or live-user upload permitted yet.

## 5. Technical impact

Retain Flutter, Spring Boot/Modulith, PostgreSQL/Flyway, Keycloak/OIDC/PKCE, GitHub monorepo, local Docker. Keep Phase 1A JWT and provisioning; verify it locally before new features. Adult eligibility remains a feature gate. Prioritise identity, profile, nutrition, workout, activity, notification, privacy, media and reporting modules. Defer React gym admin UI, tenancy/commerce code, payment SDKs, Valkey and separate Python inference runtime unless measured need. Existing starter components can remain dormant; do not delete database history or rewrite commits. Use Spring HTTP client and secrets via environment; no vendor keys in Flutter. Add user-scoped authorisation, data minimisation, secure mobile token storage, contract tests, migration tests and rate limiting. Offline local store is a proposed Flutter implementation choice; encrypt/minimise sensitive cached data and clear on logout; sync using stable record IDs and version conflicts. Health APIs are optional, with manual fallback. Personal nutrition/workout suggestions use deterministic reviewed rules; no medical diagnosis, extreme deficits or compensatory exercise.

## 6. Implementation order

1. Verify Phase 1A patch and CI; commit this scope amendment, keep identity changes; complete profile, adult gate and mobile OIDC integration.
2. Flutter design system and navigation; Today dashboard with loading/error/empty states; onboarding and profile.
3. Manual nutrition catalogue and diary, user-owned APIs and persistence; targets optional and editable.
4. Photo recognition adapter + mock, compare providers using test images, integrate confirmed result; budget and privacy gates before external production traffic.
5. Exercise catalogue, weekly workout generation and workout player, reviewed original/licensed demonstrations.
6. Activity/health sync, hydration and optional measurements, progress charts, reminders and privacy/export/delete.
7. Internal beta, accessibility, device performance, API resilience, health-data permission review, cost/accuracy tests, app-store submission and release.
8. Subsequent release: gym discovery, invites, gym verification/admin/operations, physical membership payments; consider digital subscriptions separately after explicit approval.

## 7. Open decisions / release gates

- Photo API provider, production budget/usage cap, commercial terms, data retention and processing location; no indefinite free service assumed.
- Short video at first release or later; original requirement not silently removed.
- Exact adult eligibility process, social sign-in methods, supported OS minimums, fitness-data archival duration and photo retention policy.
- Catalogue rights, exercise media licensing, expert review, validation thresholds and representative device performance targets.
- Additional features above (hydration, measurements, favourites, health integrations) are recommended; no binding scope expansion without review. No production charges or ads/subscription implementation authorised.
- Verify current Git branch and Phase 1A test status before applying code changes. No repository write or runtime build done for this amendment.

## References (checked 7 Dec 2026)

- LogMeal API plans: https://logmeal.com/api/pricing/ ; docs: https://docs.logmeal.com/docs/guides-getting-started-quickstart
- Calorie Mama API: https://dev.caloriemama.ai/docs
- Gemini API pricing and data handling: https://ai.google.dev/gemini-api/docs/pricing ; https://ai.google.dev/gemini-api/terms
- USDA FoodData Central: https://fdc.nal.usda.gov/api-guide/
- Open Food Facts: https://openfoodfacts.github.io/documentation/docs/Product-Opener/api/
- NIN food composition: https://nin.res.in/researchdivision/foodcomposition.html
- HealthKit active energy: https://developer.apple.com/documentation/healthkit/hkquantitytypeidentifier/activeenergyburned
- Health Connect types: https://developer.android.com/health-and-fitness/health-connect/data-types
