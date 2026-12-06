# Formivaro — High-Level Design

**Version:** 1.0 | **Date:** 6 December 2026 | **Status:** Proposed technical baseline for implementation review

**Source:** Formivaro PRD v1.0 and product owner's subsequent approval to proceed. The architecture includes the previously recommended launch modules. Commercial terms, legal clearance, exact feature policies and measured capacity remain open; design for configurability rather than inventing values. Formivaro remains the working brand until cleared.

## 01 / Architecture overview and decision record

**Goals:** Cross-platform Android/iOS app, shared multi-gym marketplace, gym/platform administration, online payments, private fitness tracking, open-model AI and full approved release before public launch. Optimise for one developer with AI-assisted coding and low initial recurring cost. Internal incremental builds and closed pilots are not public MVPs.

| ADR | Technical direction and rationale |
|---|---|
| A01 | Flutter / Dart mobile app; shared UI, native adapters for camera, health and billing. React / TypeScript responsive admin portal. |
| A02 | Java 21 LTS, compatible supported Spring Boot and Spring Modulith release; package-by-feature, enforce dependency boundaries, one deployable business backend. Pin exact versions at foundation. |
| A03 | PostgreSQL + Flyway; shared database, separate domain schemas and least-privileged roles; durable outbox, inbox and job queue. Defer Redis/Valkey, Kafka and search cluster. |
| A04 | Python / FastAPI private inference service; versioned model adapter and structured responses; no direct business database access. |
| A05 | Keycloak OIDC identity candidate; mobile authorisation code + PKCE, admin web BFF/session, privileged MFA. No home-grown password/token service. |
| A06 | S3-compatible media; separate private uploads, verified public media and exercise assets. Signed uploads/downloads and quarantine. |
| A07 | Payment provider abstraction; Razorpay/Route candidate if India-first; separate StoreKit/Google Play Billing for digital premium. No card data stored. |
| A08 | Docker Compose dev; CI builds native ARM64 where supported. Production Linux deployment sized after load/model tests. Avoid Kubernetes initially. |
| A09 | REST/OpenAPI, UTC instants, IANA time zones, money in integer minor units + ISO currency; versioned domain events. |

**Logical containers:** Mobile and browser → HTTPS reverse proxy → Spring Boot REST/BFF. Clients authenticate with Keycloak. Backend connects to PostgreSQL, object storage, notification and payment providers. A private job worker invokes the AI service and media tools; worker returns validated results to owning modules. Mobile connects directly to native health and app-store APIs; signed media URLs are restricted to authorised objects. The AI service and database are never internet-facing. Public media delivery is separate from private health media.

**Scaling philosophy:** Scale API replicas and AI workers independently; use a database-backed queue at first. Extract a domain into a service only when workload, isolation or team ownership provides a measured reason. No shared business data between independently deployed services other than explicit contracts.

## 02 / Domains, ownership and integration

| Module | Owns / responsibilities | PRD coverage |
|---|---|---|
| identity | Global account mapping, adult gate, user settings, access assignments | D02, DAT-02 |
| tenancy | Gym applications, approval, roles, branches, tenant policies | GYM-01, GYM-07/09 |
| marketplace | Public listings, invite redemption, published plan/offer catalogue, reviews | GYM-02–05,08 |
| membership | Membership lifecycle, expiry, plan version snapshots, member roster | GYM-06/07 |
| commerce | Quotes, orders, payments, provider events, refunds, settlement ledger | PAY-01–05 |
| entitlement | Store subscription verification, premium access, quotas, ad eligibility | PAY-04, MON-01/02 |
| media | Upload intents, object ownership, validation, moderation, asset rights | GYM-05, WRK-04 |
| nutrition | Food catalogue, scan review, meals, nutrients, daily consumption | NUT-01–06 |
| workout | Exercise catalogue, questionnaire, plan versions, session logs | WRK-01–06 |
| activity | Observations, source reconciliation, goals, body/water logs, summaries | FIT-01–03 |
| coaching | Staff/trainer assignment, availability, booking and consent-scoped chat | Section 08 |
| gymops | QR attendance, classes, capacity, equipment maintenance | Section 08 |
| engagement | Referrals, achievements, fitness assistant facade | Section 08 |
| notification | Preferences, reminder jobs, push/in-app delivery and opt-outs | NOT-01/02 |
| privacy | Consent grants, export/deletion coordination, retention, audit requests | DAT-01/02 |
| reporting | Tenant-scoped aggregate revenue and membership; personal reports | GYM-08, FIT-03 |
| ai | Inference orchestration, job lifecycle, model version and quota reservation | NUT-06, WRK-01 |

**Module contract:** Each module exposes a narrow application API and domain events. Internal entities/repositories are inaccessible to other modules; no cross-module JPA object graphs. Use stable IDs and explicit read projections. Foreign keys within ownership boundaries; cross-domain integrity through application services and deliberately reviewed constraints. Spring Modulith verification and architecture tests must reject cycles. For immediate invariants use synchronous application calls in a transaction; use persisted events for independent side effects.

**Events:** GymApproved, PlanPublished, OrderPaid, MembershipActivated, MembershipExpired, PaymentRefunded, PremiumChanged, FoodAnalysisCompleted, MealConfirmed, WorkoutPlanCreated, ActivitySummaryUpdated, ConsentRevoked, DataDeletionRequested. Each envelope includes event ID, schema version, correlation ID, occurredAt and aggregate ID; tenant ID only when applicable. Do not put raw health measurements or media in cross-domain events; consumers fetch minimum authorised data. Persist outbox with state mutation; at-least-once delivery and unique consumer/event inbox keys. No promise of exactly-once delivery.

## 03 / Identity, tenant isolation and storage model

**Access scopes:** Global platform administrator (verification and restricted support), gym owner/admin (own gym), delegated staff/trainer (explicit assigned privileges), adult customer (own data). A user may be a customer of many gyms and an admin of a subset; memberships never grant admin permissions. Independent fitness user is supported. Trainer access to specific health categories is optional, purpose-limited, expires or is revocable; the platform admin does not have routine health-data access.

**Enforcement:** Validate JWT issuer, audience, expiry and signature; authorise each request against current database role/tenant relationship. A route's gym ID is an input, not trusted identity. Separate public listing projections from private tenant records. Apply PostgreSQL RLS to tenant/private data where appropriate, using transaction-local verified context, FORCE RLS where needed, runtime role that is not owner/superuser/BYPASSRLS, separate migration role and tested pool reset. Public and privileged operations use explicitly scoped service paths, not a general RLS bypass. Composite tenant constraints prevent accidental cross-gym references. Test horizontal and vertical privilege escalation, media, jobs and exports.

| Data group | Main logical entities and scope |
|---|---|
| Account | user, identity_subject, user_preference, tenant_role, consent_grant (global user / scoped role) |
| Gym | gym, application, branch, invite, plan, plan_version, offer, review, media_ref (tenant) |
| Commerce | quote, order, payment_attempt, provider_event, refund, transfer, ledger_entry, membership (tenant + purchaser) |
| Digital | store_transaction, subscription, entitlement, usage_reservation (user) |
| Nutrition | food, nutrient_version, recipe, scan_job, scan_item, meal, meal_item (catalogue global; logs user-private) |
| Training | exercise, asset_license, questionnaire, workout_plan, plan_day, plan_exercise, workout_session, set_log (catalogue global; logs private) |
| Fitness | activity_observation, daily_summary, goal_version, hydration, measurement, progress_media (user-private) |
| Operations | attendance, trainer_booking, class_session, reservation, equipment, chat (tenant or explicit participant scope) |
| Infrastructure | media_asset, job, outbox, inbox, notification, audit_event, export_request, deletion_request |

**Data conventions:** UUID identifiers; created/updated timestamps, optimistic version on editable aggregates; historical plan/food/goal versions immutable where needed. Use decimal nutrient quantities and explicit units. Calendar reporting preserves source interval, local day and zone policy. Unique external transaction IDs, client mutation IDs and source record IDs. Index tenant/status, user/date, due job/notification and provider IDs; assess time partitioning only with measured data. Never persist payment card or secret data. Catalogue and derived history deletion handled by owning modules; separate financial retention from fitness retention.

## 04 / Mobile, admin and API contracts

**Mobile architecture:** Feature modules (auth, home, gyms, checkout, scan, nutrition, workout, activity, progress, profile); view/view-model, repositories and service adapters. Riverpod candidate for dependency/state management; typed OpenAPI-generated client, go_router candidate for navigation, platform secure storage for tokens. Keep cached sensitive data encrypted, minimal and user-scoped; purge on logout/deletion. Local SQLite outbox for offline meal/workout entries with client mutation ID and server version; retry with backoff, explicit edit conflict resolution. Offline checkout, role changes and consent grants are disabled. Light/dark design tokens, English ARB strings and locale-aware formats; accessibility and reduced motion.

**Admin portal:** Responsive React / TypeScript with role-aware routes, backend-for-frontend session and CSRF protection; no persistent browser bearer tokens. Gym owner sees only selected authorised tenant; Super Admin verification/moderation separate. No direct database/browser-to-AI access. Invite deep links are verified server-side; universal/app links and expiry checks.

| API family (illustrative, not frozen) | Operations |
|---|---|
| /api/v1/me, /gyms | Profile, preferences, list/discover, submit and verify gym, invitations |
| /gyms/{gymId}/plans, /offers | Versioned plan/offer creation, publication and retirement |
| /orders, /memberships | Server quote/order creation, checkout status, receipts, refund requests |
| /webhooks/{provider}, /entitlements | Signed provider callbacks; store purchase verification and restore |
| /media/uploads, /food-scans | Scoped upload intent, complete upload, create job, poll result, review |
| /me/meals, /me/nutrition | Confirm, edit, delete meals and retrieve summaries |
| /me/workout-plans, /exercises | Questionnaire, generate plan, catalogue, swap, session logging |
| /me/activity, /me/goals, /me/progress | Batch sync, goal version, 12-month summaries |
| /gyms/{gymId}/attendance, /classes, /bookings | Tenant-scoped operations, capacity and reservations |
| /me/consents, /me/exports, /me/deletion | Share/revoke, privacy requests and job status |

**HTTP conventions:** JSON; versioned resources; cursor pagination; RFC 9457-style problem response with stable code and trace ID; no sensitive values in errors. POST mutations requiring replay protection carry Idempotency-Key scoped to principal, operation and payload digest; conflicting reuse fails. ETag/version for concurrent edits. Asynchronous create returns 202 + job ID and status URL, bounded polling with retry hints. OpenAPI defines schemas, validation and examples; contract tests run on CI. Endpoint names and schema details are finalised in LLD.

## 05 / Commerce and subscriptions

**Gym checkout flow:** 1. Server validates gym approval, plan version, offer eligibility and user membership rules; calculates quote with currency, price and applicable tax configuration. 2. Persist pending order + attempt; create gateway order with unique reference, retry safely by reconciliation if uncertain. 3. App opens provider checkout; client success is only a signal. 4. Verify raw signed webhook and deduplicate provider event ID; persist inbox before acknowledging. 5. Check captured/paid state, provider order/amount/currency and account binding; lock order and advance allowed state. 6. Atomically mark paid, grant membership through owning module and persist event; idempotent notification/receipt thereafter. 7. Reconcile pending/unmatched orders against provider; handle refunds, chargebacks and transfer reversal separately. Never grant access solely from the client callback or payment authorisation.

**State machines:** Order CREATED → PENDING → PAID / FAILED / CANCELLED; refund/dispute tracked separately from original payment. Membership PENDING → ACTIVE → EXPIRED / CANCELLED / REVOKED as policy allows. Settlement PENDING → TRANSFERRED → SETTLED / FAILED / REVERSED. Events may arrive out of order; use provider canonical status and monotonic transitions, not arrival order. Unique order-to-membership grant; immutable ledger entries and compensating entries for corrections. Partial refunds, same-gym overlaps, expiry anchors, pause, tax invoice issuer and revocation rules are unresolved commercial policies.

**Provider strategy:** Candidate Razorpay Route supports linked accounts for marketplace payouts [S5]. Gym verification in Formivaro is not payment-provider KYC. Require both relevant approvals before selling. Let licensed provider handle funds; no internal stored-value wallet. Commission, settlement delay, refund liabilities and provider eligibility require sign-off. Keep test adapters for local CI; no live credentials in repository.

**Digital premium:** Separate app-store product identifiers and server entitlement mapping. Verify store transactions server-side, bind them to one account, process signed lifecycle notifications, periodically reconcile, support restore purchase, expiration, refund, grace and cancellation according to store status. A gym membership is not a premium AI entitlement. Physical services and digital subscriptions use distinct compliant checkout routes [S3/S4]. No health data sent to billing metadata or advertisements. Non-personalised ads for free adults only, outside sensitive screens; premium suppresses SDK loading/display. Ad network and placements require policy review.

## 06 / AI inference and nutrition pipeline

**Service boundary:** Backend owns quotas, job state, authorisation, business rules and all durable user records. AI service accepts authenticated private requests with job ID, purpose, short-lived media read URL, model/task version and minimal necessary inputs. It returns a strict schema; no user database credentials, payment access, arbitrary URL fetching, tool execution or write authority. Network allowlist and media limits; user media treated as untrusted, including embedded text instructions.

**Food scan flow:** Client captures photo/video → signed direct upload to private quarantine → media validation, strip metadata, bounded frame extraction/transcoding → enqueue AI job → identify distinct foods across frames and uncertain portions → backend maps candidates to versioned nutrition/recipe database → user reviews/corrects quantities, oil, cooking method and missing items → deterministic calorie/macro calculation → explicit confirm creates meal → recompute day summaries. Never count repeated frames as repeated servings. Unrecognised foods, hidden ingredients and ambiguous quantities must trigger uncertainty or manual fallback. A failed scan never creates a meal.

**Calculation:** For each confirmed item, nutrient amount = edible grams × nutrient per 100 g / 100. Keep original units, conversion provenance and recipe/nutrient version. Estimate ranges when portions uncertain, do not claim calibrated confidence without testing. USDA FoodData Central is a public-domain candidate [S9]; Indian/regional food and recipe data require separate quality and commercial rights review. User-entered package label and manual foods clearly identified. Preserve confirmed historical values when catalogue updates unless user requests recalculation.

**Candidate models:** Qwen3-VL-4B-Instruct (model card Apache 2.0 [S10]) for vision; existing small local Qwen language model for constrained explanations and plan suggestions. Open weights do not necessarily mean OSI open-source; review code, weights, redistribution and quantisation licences against user's requirement before approval. On Mac M5 16 GB use native local runtime (Ollama/MLX candidate) outside Docker for acceleration; limit resolution, context and concurrency; no performance guarantee. Production benchmark CPU/GPU, on-device preprocessing first; server inference only where required. Never train on user uploads by default.

**Job lifecycle:** QUEUED → RUNNING → REVIEW_REQUIRED / SUCCEEDED / FAILED / CANCELLED; retry transient errors with exponential backoff and jitter, lease/heartbeat and max attempts; dead-letter/admin replay with restricted access. Atomic claim using row lock and SKIP LOCKED; release transaction before inference. Fencing attempt token rejects stale completions. Idempotent result writes; reserve quota once, settle/release under approved policy. Cancellation/deletion prevents stale result commit and removes temp media. Use per-user concurrency, bounded queue and budget kill switch; retain manual entry during outages.

**Validation gate:** Held-out consented/licensed food dataset with weighed portions, mixed Indian dishes, oil/recipe variation, lighting, multiple foods and video duplicates. Measure recognition precision/recall, coverage/abstention, calorie absolute error and signed bias, portion error, latency percentiles, peak RAM and cost/scan; stratify by cuisine and item type. Fitness/nutrition professional reviews guidance; target thresholds approved before launch. Version model, prompt, food data and evaluation results; roll back using registry. No fabricated model accuracy.

## 07 / Workout generation and health tracking

**Workout planner:** Intake validates adult status, goal, experience, available days, session length, equipment, preferences and optional limitations. Rule engine filters an expert-reviewed exercise catalogue; template planner selects appropriate split, rest days, sets, reps, intensity and alternatives. Optional model ranks eligible exercise IDs and explains choices; schema validator rejects nonexistent exercises, missing rights-cleared animations, excessive volume, incompatible equipment and day mismatch. Return deterministic safe template if inference fails. If symptoms or limitations indicate need for clinical clearance, defer relevant plan rather than offering rehabilitation. No extreme weight-loss or compensatory exercise recommendations. Store questionnaire/plan version, source and approved modifications; completed sessions immutable with explicit corrections.

**Exercise media:** Catalogue stable IDs, muscles, equipment, difficulty, contraindications/cautions, instructions and asset variants. Original Blender animations or commercially licensed MP4/animated assets with licence, attribution, territory and expiry. Lightweight looping MP4 with still image, captions, accessible text and reduced-motion option; glTF optional after device tests. Never let AI invent exercise names or animation links. Admin review before publishing and asset takedown workflow.

**Activity sync:** Native HealthKit and Android Health Connect read only approved permissions; optional manual input if no access. Apple distinguishes active and resting energy [S7]; Android aggregate APIs provide activity deduplication for supported types [S8]. Preserve provider/source identifiers, metric, interval, value, unit, revision and coverage. Use platform aggregation and documented source precedence; avoid adding overlapping imported and manually logged exercise. For overlapping devices, use one selected canonical source per metric/period until reconciliation rules verified. Incremental sync with cursor/changes, retry and deletion handling; historical backfill limited by permissions and rolling year. On-device permissions must be revocable. Distinguish missing/stale from zero and active from total burn.

**Summary / reminders:** Recompute affected local days from confirmed meals and canonical activity; store goal version and zone policy. Use daily summaries for week/month/year reports; query only rolling 12 months of active history, define leap-day boundary in LLD. Scheduler calculates user-local reminder window, respects opt-in, quiet hours, pause/rest days, rate limit and freshness. Send a neutral check-in only when data is sufficient and goal not met; never encourage compensating for eating or excessive exercise. No sensitive lock-screen payload by default. Push is best-effort; in-app status authoritative, duplicate suppression by user/rule/local day.

## 08 / Other launch modules and consistency rules

| Capability | Architectural handling |
|---|---|
| QR attendance | Signed short-lived gym/branch challenge, server validates active membership, expiry and anti-replay; no health data in QR. |
| Trainers and chat | Tenant-scoped trainer assignment and bookings; explicit participant ACL, consent-scoped health share, report/block and moderation. No routine staff access to private logs. |
| Classes | Schedule, capacity and transactional reservations; lock capacity during booking, prevent duplicate reservation, waitlist and cancellation policy configurable. |
| Body and hydration | User-private logs, progress photo storage segregated; optional hydration/reminders, no required body photos. |
| Diet and chatbot | Nutrition catalogue + deterministic constraints, retrieval of curated wellness content only; refuse unsafe advice, no diagnosis, no unchecked model actions. Barcode/voice are adapter candidates; rights and scope confirmed before coding. |
| Engagement | Non-coercive achievements, referral ledger with anti-abuse, no reward for under-eating/excessive burn. Reward eligibility and amounts configurable. |
| Gym operations | Branch scope, equipment maintenance, ratings moderation, tenant aggregate analytics; no health-data analytics for advertising. |
| White-label later | Keep tenant brand settings separate from global design system; no separate branded binaries or domain routing for v1. |

**Cross-domain invariants:** Gym suspension blocks new listings/sales, not lawful refund/support access. Membership entitlement is checked independently for each gym. Class capacity and QR check-in operate only under approved rules. Content is rights-reviewed and moderatable. Optional modules are independently feature-flagged for internal rollout, not omitted from the approved public release without change control.

## 09 / Privacy, security and retention

**Security:** TLS external and internal as appropriate; service auth for AI; encryption at rest with managed keys, secure mobile storage, secret manager in production, rotate credentials, admin MFA and reauthentication for sensitive changes. Apply rate limits for auth, uploads, scans, invites and webhooks; validate MIME by content, size/duration, decompression bombs, quarantine and malware checks. Signed URLs scoped to object/method/expiry, private buckets by default; public showcase derivatives separate. No raw tokens, food images, health metrics, card data or full webhook bodies in logs. Redact traces, audit privileged reads/writes, make audit append-only/restricted; alert on anomalous access. Dependency scanning, SBOM, pinned images/models, threat modelling and penetration test.

**Consent and ads:** Explicit purpose and granular health/trainer permissions; revoke immediately in API checks, invalidate cached share/export links and async jobs, reconcile deletion. Keep advertising SDK/data flows isolated; do not expose health/fitness records, inferred health segments or health permissions to ads. If no compliant network, use reviewed first-party contextual placements until resolved. Adults only; age gate and suspicious-minor handling, future minors require separate privacy/fitness review. Store and jurisdiction policies revalidated before release; no legal compliance guarantee.

**Retention:** Rolling 12 months active reporting. Proposed explicit export or deletion preference before expiry; no indefinite archive by default. Decide exact notice period, grace period, archive option and backup expiry before launch. Generate user-scoped CSV/JSON export with expiring authenticated link and no other users' private records. Delete or anonymise fitness rows, derivatives, media, pending jobs and local caches as applicable; retain legally required commerce records separately. Restore runbook replays deletion tombstones before service resumes. Track completion across modules, avoid resurrecting deleted data. Raw scan media retention minimised; user-visible policy and separate consent for any reuse.

## 10 / Deployment, reliability and cost model

**Local on Mac:** Java/Gradle or Maven wrapper, Flutter SDK/Xcode/Android SDK, Node, Python virtual environment, native model runtime. Compose provides PostgreSQL, Keycloak, S3-compatible dev storage and optional backend/web/worker containers. Test gateway and push adapters with synthetic data. Do not expose laptop, dev buckets or model ports publicly. Run AI native to exploit Apple Silicon; avoid concurrent large models/emulators under memory pressure. No real user health data in dev/test.

**Production reference:** HTTPS edge → stateless backend + admin web/BFF; private network PostgreSQL with encrypted backups, durable object storage and worker processes. AI on separate compute only when benchmarks justify it. Isolate dev/staging/prod accounts, DB, keys, buckets and payment modes. Start with modest paid production resources if free tiers cannot meet privacy/reliability; no free-tier guarantee. Container images immutable, non-root; readiness/liveness, graceful termination and rolling deployment. Flyway expand/contract migrations; backups before destructive changes; rollback app with compatible schema. Use single region initially subject to residency requirements, not an unapproved vendor or region.

| Proposed target | Measurement / condition |
|---|---|
| Availability 99.5% monthly | Synthetic API checks; define dependency exclusions and workload before approval. |
| Ordinary API p95 < 500 ms | Agreed concurrency/data volume; exclude media transfer/inference, measure separately. |
| AI | Queue wait, p50/p95 inference, error/abstention, memory and cost; target after benchmark. |
| Recovery RPO 24 h / RTO 4 h | Proposed initial targets; test restores, payment reconciliation and tombstones. |
| Capacity | No forecast given; load test staged concurrency, connection pools, queue age and storage. |

**Cost model:** Monthly fixed hosting + database/backup + storage GB-month + media egress + inference compute hours + observability + messaging + provider fees + store fees. Compute hours ≈ monthly scans × average worker seconds / 3600, adjusted for utilisation/retries; model benchmark required. Use queue caps, media duration limits, user quotas, daily spend alerts and graceful degradation. Payment processing and app-store costs cannot be assumed zero. No production cost commitment or user-count assumption.

**Observability:** OpenTelemetry correlation, structured redacted logs, metrics and traces. Alerts for payment inbox failures, reconciliation mismatch, old jobs, queue depth, storage growth, push failures, elevated 5xx, DB pool saturation, backup failure and deletion backlog. Runbooks for provider outage, AI outage, accidental tenant exposure, secret compromise and restore. Manual meal logging and existing plans remain available when AI fails; purchases show pending rather than false success.

## 11 / Engineering plan, testing and release gates

**Monorepo:** apps/mobile-flutter, apps/admin-web, services/backend-spring-boot, services/ai-service-python, packages/api-contracts, packages/exercise-library, packages/nutrition-database, infrastructure/docker, infrastructure/monitoring, tests/e2e, docs/requirements, docs/architecture, docs/adr, .github/workflows, AGENTS.md, .env.example. Keep model weights/media out of Git; checksummed licensed artefact registry. Protect main with reviewed PRs and required CI. AGENTS.md requires domain ownership, PRD traceability, no unapproved policies, migrations, tests, privacy and no credentials.

| Internal phase | Exit criteria |
|---|---|
| 1 Foundation | Version-pinned skeleton, local Compose, health check, CI, API contract, identity/tenant tests. |
| 2 Gym and commerce | Verified gym, plan publish, two independent memberships, sandbox duplicate/refund/reconciliation tests. |
| 3 AI nutrition | Upload/job/manual fallback, confirmed meal totals; weighed-food benchmark and rights review. |
| 4 Workout and activity | Validated plans for selected days, licensed animations, native health sync and year boundary/reminder tests. |
| 5 Extended features | Attendance, coaching, classes, hydration, body, diet/chat, engagement, operations, privacy and premium/ads tested. |
| 6 Integrated pilot | Security, accessibility, load/restore tests, privacy and billing review, approved model and costs, closed beta. |
| 7 Public launch | All approved features accepted, support/on-call, store submissions and verified production configurations. |

**Test matrix:** JUnit/Mockito for rules, Testcontainers PostgreSQL/Keycloak integration, Modulith dependency verification, API contract tests, Flutter unit/widget/device tests, React component/browser E2E, Python model/schema tests. Negative tests for cross-gym access, expired invite, double payment, out-of-order webhook, amount mismatch, subscription refund, quota retry, duplicate health sources, stale data, year boundary, time-zone change, exercise constraint failure, media attack, consent revocation, export/delete while inference in flight, restore after deletion, premium no ads. Fitness review and evaluation dataset are independent launch gates. Store sandbox and real devices required, not simulator-only. No critical/high security issues or unresolved blocking policies at release.

## 12 / Open decisions and references

| Register | Outstanding / owner |
|---|---|
| D01 | Working name clearance, launch country and jurisdiction; product/legal. |
| D02/03 | Exact roles, gym verification evidence, branch/review/invite and membership overlap/renewal/pause policy; product. |
| D04 | Provider KYC/Route eligibility, commission, currency, tax, settlement/refunds and disputes; product/finance/legal. |
| D05 | Subscription products, quotas, prices, ad network/placements; product/finance/privacy. |
| D06/07 | Trainer consent scope, food data rights, health sync coverage, fitness rules and reminders; product/fitness/privacy. |
| D08 | Exact model/runtime licences, benchmark, OS versions, provider and budget, capacity; engineering/product. |
| D09 | Export/expiry defaults, raw media and backup retention, age gate and lawful finance retention; product/legal. |
| D10/11 | Exact additional-module acceptance scope, SLOs, AI thresholds, content library, support and release sign-off; product/engineering. |

**References (reviewed 6 Dec 2026; revalidate before implementation):**
- [S1] Spring Modulith verification and events: https://docs.spring.io/spring-modulith/reference/verification.html ; https://docs.spring.io/spring-modulith/reference/events.html
- [S2] Flutter architecture and offline-first: https://docs.flutter.dev/app-architecture ; https://docs.flutter.dev/app-architecture/design-patterns/offline-first
- [S3] Apple App Review Guidelines: https://developer.apple.com/app-store/review/guidelines/
- [S4] Google Play Payments: https://support.google.com/googleplay/android-developer/answer/9858738?hl=en
- [S5] Razorpay Route: https://razorpay.com/route/
- [S6] PostgreSQL row security: https://www.postgresql.org/docs/18/ddl-rowsecurity.html
- [S7] Apple HealthKit active energy: https://developer.apple.com/documentation/healthkit/hkquantitytypeidentifier/activeenergyburned
- [S8] Android Health Connect aggregation: https://developer.android.com/health-and-fitness/health-connect/aggregate-data
- [S9] USDA FoodData Central API: https://fdc.nal.usda.gov/api-guide/
- [S10] Qwen3-VL-4B-Instruct model card: https://huggingface.co/Qwen/Qwen3-VL-4B-Instruct

**Next deliverable:** LLD with physical database ERD, Flyway migration plan, API request/response schemas, permission matrix, sequence diagrams, state transition tables, module dependencies and test IDs. Start project foundation after LLD review. This HLD is design, not implemented software, benchmark report, verified security/compliance, legal advice or production deployment. No repository has been created and no payment/health accounts connected.
