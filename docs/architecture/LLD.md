# Formivaro — Low-Level Design (LLD)

Version 1.0 | 6 December 2026 | Design baseline for implementation review

**Inputs:** Formivaro PRD v1.0 and HLD v1.0, plus product owner's approval to proceed. Scope includes the recommended modules for planning; exact commercial terms, external provider eligibility, jurisdiction, model benchmarks, retention defaults and optional policies remain open. This is not deployed software. Companion SQL and OpenAPI files are review drafts, not a complete migration set or complete client contract.

## 1. Implementation conventions and module contracts

Java 21; compatible supported Spring Boot and Spring Modulith versions to be pinned at foundation. PostgreSQL, Flyway, Keycloak, Flutter, React/TypeScript, FastAPI. One backend deployable plus independently runnable AI workers. Use package-by-feature under `com.formivaro`; public module interfaces and events reside in the module root or an explicitly declared named interface; `internal` contains controllers, application services, domain, persistence and adapters. DTOs separate from JPA entities. No cross-module JPA associations. Dependencies below are allowed synchronous dependencies; domain events replace reverse calls. Shared contains only infrastructure primitives (clock, IDs, problem mapping), no business logic.

| Module | Application port / main aggregate | Allowed business dependencies |
|---|---|---|
| identity | AccountOperations / UserAccount | none |
| tenancy | GymOperations, TenantAccess / Gym | identity |
| media | MediaOperations / MediaAsset | identity, tenancy |
| marketplace | CatalogOperations / Plan, Offer, Listing | tenancy, media |
| membership | MembershipOperations / Membership | identity, tenancy, marketplace |
| commerce | CheckoutOperations / Order, Refund, Settlement | membership, marketplace, tenancy |
| entitlement | EntitlementOperations / Subscription, QuotaReservation | identity |
| ai | InferenceOperations / InferenceJob | entitlement, media |
| nutrition | NutritionOperations / Meal, FoodScan | identity, media, ai |
| workout | WorkoutOperations / WorkoutPlan, WorkoutSession | identity, media, ai |
| activity | ActivityOperations / Goal, DailySummary | identity |
| coaching | CoachingOperations / Booking, Conversation | tenancy, membership, identity |
| gymops | Operations / Attendance, ClassSession, Equipment | tenancy, membership |
| engagement | EngagementOperations / Referral, Achievement, AssistantSession | identity, entitlement, ai |
| notification | NotificationOperations / Delivery | identity |
| privacy | PrivacyOperations / Consent, PrivacyRequest | identity; owning modules via events/ports |
| reporting | ReportingQueries / Projection | events from owning modules |

Private access is enforced in each owning module. Consent checks use a narrowly scoped read interface (no reverse dependencies from privacy); implement it in a shared identity-access boundary or separate interface package, then verify the actual dependency graph. Never introduce cycles to implement reporting or deletion. Use Spring Modulith verification on every build. Transaction boundaries at command services; read-only transactions for queries; no external HTTP calls while holding database locks. Persist outbox event in same transaction as state change. Use event consumer inbox uniqueness. Trace ID propagated across API, jobs and events.

### Example class relationships

```mermaid
classDiagram
  class CheckoutController
  class CheckoutService
  class OrderRepository
  class PaymentGateway {
    <<interface>>
    +createOrder(command)
    +getCanonicalStatus(reference)
    +verifyWebhook(rawBody, headers)
  }
  class MembershipOperations {
    <<interface>>
    +grantFromPaidOrder(command)
  }
  class Order {
    +markPaid(verifiedCapture)
    +cancel()
  }
  CheckoutController --> CheckoutService
  CheckoutService --> OrderRepository
  CheckoutService --> PaymentGateway
  CheckoutService --> MembershipOperations
  OrderRepository --> Order
```

## 2. Physical data design

Conventions: all identifiers UUID supplied by application; `timestamptz` UTC instants, `date` user-local calendar date, `text` with bounded input validation or CHECK for states, `bigint` integer minor units for money plus `char(3)` ISO currency, `numeric(12,3)` quantities and nutrient amounts; JSONB only for versioned snapshots/limited structured metadata. No raw passwords, card data, secrets or free-form clinical notes in logs. Unless stated, entities have `id uuid PK`, `created_at timestamptz NOT NULL`; mutable aggregate adds `updated_at`, `version bigint NOT NULL DEFAULT 0`. `!` means not null, `?` nullable; named foreign references are logical cross-domain links unless explicitly implemented in SQL. `U` unique, `I` index, `C` check. All tenant-child references use `(gym_id, id)` composite keys where applicable. All private children reference `(user_id, id)` where applicable. Cross-module FK/deletion rules need migration review; no broad cascading account deletion.

### 2.1 Identity, tenancy, catalogue and membership

| Table | Business columns (besides conventions) | Constraints / indexes |
|---|---|---|
| identity.user_account | status!, adult_verified_at?, time_zone!, locale!, display_name?, deletion_started_at? | C status ACTIVE/LOCKED/DELETING/DELETED; no access if adult gate incomplete |
| identity.identity_subject | user_id!, issuer!, subject! | U issuer+subject; I user_id |
| identity.preference | user_id!, theme!, units!, marketing_opt_in! | U user_id; theme SYSTEM/LIGHT/DARK |
| tenancy.gym | name!, slug!, status!, owner_id!, address!, country!, lat?, lon? | U slug; I status+country; bounds coordinates |
| tenancy.application | gym_id!, applicant_id!, status!, evidence_asset_ids!, reviewer_id?, reason?, reviewed_at? | I status+created_at; evidence private |
| tenancy.branch | gym_id!, name!, address!, opening_hours!, status! | U gym_id+id; I gym_id+status |
| tenancy.role_assignment | gym_id!, user_id!, role!, state!, granted_by!, expires_at? | U gym_id+user_id+role; I user_id+state |
| tenancy.platform_role | user_id!, role!, state!, granted_by! | U user_id+role; separate privileged grant flow |
| marketplace.listing | gym_id!, visibility!, description!, public_address!, facilities!, published_at? | U gym_id; I visibility; only approved projection public |
| marketplace.plan | gym_id!, title!, status!, current_version_id? | U gym_id+id; I gym_id+status |
| marketplace.plan_version | gym_id!, plan_id!, revision!, amount_minor!, currency!, duration_unit!, duration_count!, benefits!, terms!, effective_from! | U gym_id+plan_id+revision; nonnegative money, positive duration; immutable after publication |
| marketplace.offer | gym_id!, plan_id?, code?, discount_kind!, discount_value!, start_at!, end_at!, max_uses?, status! | I gym_id+status+end_at; discount bounds; no implicit stacking |
| marketplace.offer_redemption | gym_id!, offer_id!, order_id!, user_id!, status!, expires_at? | U offer_id+order_id; lock counter on reserve/consume/release |
| marketplace.invite | gym_id!, token_digest!, expires_at!, revoked_at?, use_limit?, use_count! | U digest; atomic consume; never store raw token |
| marketplace.review | gym_id!, user_id!, rating!, body?, moderation_state! | C rating 1..5; U gym_id+user_id (proposed one editable review); I gym_id+state |
| membership.membership | gym_id!, user_id!, source_order_id!, plan_version_id!, status!, starts_at!, ends_at!, snapshot! | U source_order_id; C ends>starts; I user_id+status+ends_at, gym_id+status+ends_at |
| membership.transition | gym_id!, membership_id!, from_state?, to_state!, reason!, event_id!, actor_id? | U event_id+membership_id; append-only |

### 2.2 Commerce and entitlement

| Table | Business columns | Constraints / indexes |
|---|---|---|
| commerce.quote | gym_id!, user_id!, plan_version_id!, offer_id?, base_minor!, discount_minor!, tax_minor!, total_minor!, currency!, expires_at!, snapshot! | C total>=0, all components nonnegative; quote calculation server-only |
| commerce.purchase_order | gym_id!, user_id!, quote_id!, state!, total_minor!, currency!, snapshot!, paid_at? | U quote_id; I user_id+created_at, state+created_at; immutable money |
| commerce.payment_attempt | gym_id!, order_id!, provider!, merchant_account!, provider_order_id?, provider_payment_id?, state!, amount_minor!, currency!, reference! | U provider+merchant_account+provider_order_id; U provider+merchant_account+provider_payment_id; U reference |
| commerce.provider_event | provider!, merchant_account!, external_event_id!, payload_digest!, received_at!, state!, encrypted_payload_ref? | U provider+merchant_account+external_event_id; I state+received_at; restricted retention |
| commerce.refund | gym_id!, order_id!, payment_id!, amount_minor!, currency!, state!, provider_ref?, reason_code! | U provider refund ref scoped by account; lock payment; cumulative refunds <= captured amount |
| commerce.dispute | gym_id!, order_id!, provider!, merchant_account!, provider_case_id!, state!, amount_minor!, evidence_ref? | U provider/account/case; tenant restricted |
| commerce.settlement | gym_id!, order_id!, provider!, merchant_account!, provider_transfer_id?, amount_minor!, currency!, state!, scheduled_at? | U provider/account/transfer; I gym_id+state |
| commerce.ledger_entry | gym_id!, order_id!, transaction_group!, account_code!, signed_minor!, currency!, event_key!, line_no! | U event_key+line_no; balanced per currency at posting; corrections reverse, never overwrite |
| entitlement.store_transaction | user_id!, store!, environment!, transaction_ref!, original_ref!, product_id!, status!, verified_at!, expires_at? | U store+environment+transaction_ref; binding of original purchase chain enforced |
| entitlement.subscription | user_id!, store!, environment!, original_ref!, state!, valid_until?, last_verified_at! | U store+environment+original_ref; I user_id+state |
| entitlement.entitlement | user_id!, feature!, valid_from!, valid_until?, source_ref!, state! | I user_id+feature+state; calculate from verified stores only |
| entitlement.quota_bucket | user_id!, feature!, window_start!, window_end!, allowance!, consumed!, reserved! | U user_id+feature+window_start; all counters >=0; consumed+reserved<=allowance |
| entitlement.usage_reservation | user_id!, bucket_id!, job_id!, units!, state!, expires_at! | U job_id; release/consume idempotently under bucket lock |

No real commission, tax rate, prices or free/premium allowance is assumed. Test configuration uses explicit synthetic fixtures. Settlement remains feature-flagged until provider, financial reconciliation and refund policy are approved.

### 2.3 Media, nutrition and AI

| Table | Business columns | Constraints / indexes |
|---|---|---|
| media.asset | owner_user_id?, gym_id?, scope!, purpose!, object_key!, mime!, byte_size!, checksum!, state!, rights_id?, expires_at? | U object_key; C owner scope matches purpose; I state+expires_at; private/public storage separate |
| media.upload_intent | user_id!, gym_id?, asset_id!, expected_mime!, max_bytes!, expires_at!, completed_at? | U asset_id; I expires_at; single-use completion |
| media.asset_license | source!, author!, license_name!, commercial_ok!, mobile_ok!, attribution?, expires_at?, review_state! | publishing requires verified rights, nonexpired |
| nutrition.food | canonical_name!, locale!, source!, source_food_id?, status! | U source+source_food_id where available; search index after measured need |
| nutrition.nutrient_version | food_id!, revision!, kcal_100g!, protein_g!, carbs_g!, fat_g!, source_version!, provenance! | U food_id+revision; nonnegative values; immutable |
| nutrition.recipe | food_id!, revision!, ingredients!, yield_grams!, source!, status! | U food_id+revision; positive yield; verified rights |
| nutrition.food_scan | user_id!, asset_id!, job_id!, state!, result_version!, expires_at? | U job_id; I user_id+created_at; owner-only |
| nutrition.scan_item | user_id!, scan_id!, candidate_food_id?, label!, min_grams?, max_grams?, uncertainty!, selected_grams? | C range bounds; no fabricated calibrated confidence |
| nutrition.meal | user_id!, client_mutation_id!, scan_id?, eaten_at!, local_date!, time_zone!, meal_type!, total_kcal!, protein_g!, carbs_g!, fat_g! | U user_id+client_mutation_id; U scan_id if only one confirmed meal per scan; I user_id+local_date |
| nutrition.meal_item | user_id!, meal_id!, nutrient_version_id?, label_snapshot!, grams!, kcal!, protein_g!, carbs_g!, fat_g!, source!, portion_metadata! | positive grams; nonnegative nutrients; manual snapshot requires provenance |
| ai.inference_job | user_id!, task!, state!, input_ref!, model_version!, attempt!, max_attempts!, available_at!, lease_until?, lease_token?, result_ref?, error_code?, cancelled_at? | I state+available_at; I user_id+state; bounded retry; fenced completion |
| ai.model_registry | task!, model_name!, artifact_digest!, license_ref!, prompt_version!, evaluation_ref?, state! | U task+artifact_digest+prompt_version; approve before enabling |

### 2.4 Workout and activity

| Table | Business columns | Constraints / indexes |
|---|---|---|
| workout.exercise | canonical_name!, muscle_groups!, equipment!, difficulty!, instructions!, cautions!, asset_id!, review_state!, revision! | rights-cleared asset and expert review before publishing; stable ID, immutable published revision or separate version table |
| workout.questionnaire | user_id!, revision!, goal!, experience!, weekdays!, equipment!, duration_min!, preferences!, limitation_flags? | U user_id+revision; unique weekdays 1..7; sensitive access |
| workout.workout_plan | user_id!, questionnaire_id!, revision!, status!, source!, policy_version!, title!, starts_on! | U user_id+revision; one selected current plan per user if policy chosen |
| workout.plan_day | user_id!, plan_id!, weekday!, day_kind!, title! | U plan_id+weekday; C weekday 1..7; exactly selected workout days |
| workout.plan_exercise | user_id!, day_id!, exercise_id!, exercise_revision!, sequence!, sets?, rep_min?, rep_max?, duration_sec?, rest_sec!, snapshot! | U day_id+sequence; nonnegative rest; sets/reps or duration; safe limits from policy |
| workout.workout_session | user_id!, plan_day_id?, client_mutation_id!, started_at!, ended_at?, state! | U user_id+client_mutation_id; I user_id+started_at |
| workout.set_log | user_id!, session_id!, exercise_id!, ordinal!, reps?, load_kg?, duration_sec?, perceived_effort? | U session_id+exercise_id+ordinal; nonnegative measurements |
| activity.observation | user_id!, source!, source_record_id!, metric!, start_at!, end_at!, value!, unit!, revision!, deleted_at? | U user_id+source+source_record_id+metric; C end>=start,value>=0; I user_id+metric+start_at |
| activity.source_permission | user_id!, source!, scope!, granted_at!, revoked_at? | U user_id+source+scope; server gate independent of OS permission |
| activity.goal_version | user_id!, effective_from!, metric!, target!, unit!, enabled!, policy_version! | U user_id+metric+effective_from; positive goal; safety validation |
| activity.daily_summary | user_id!, local_date!, time_zone!, active_kcal?, total_kcal?, steps?, coverage!, algorithm_version! | U user_id+local_date; null means unknown; I user_id+local_date |
| activity.hydration | user_id!, client_mutation_id!, logged_at!, volume_ml! | U user_id+client_mutation_id; positive volume |
| activity.measurement | user_id!, kind!, value!, unit!, measured_at! | I user_id+measured_at; no inferred clinical diagnosis |
| activity.progress_media | user_id!, asset_id!, captured_at! | U asset_id; private; I user_id+captured_at |

### 2.5 Operations, coaching, engagement, notification and privacy

| Table | Business columns | Constraints / indexes |
|---|---|---|
| gymops.attendance | gym_id!, branch_id!, user_id!, membership_id!, nonce_digest!, checked_in_at! | U gym_id+branch_id+user_id+nonce_digest; I gym_id+checked_in_at; valid membership at check-in |
| gymops.class_session | gym_id!, branch_id!, instructor_id!, starts_at!, ends_at!, capacity!, state! | C capacity>0,end>start; I gym_id+starts_at |
| gymops.class_reservation | gym_id!, session_id!, user_id!, state!, waitlist_position? | U session_id+user_id; atomic capacity under session row lock |
| gymops.equipment | gym_id!, branch_id!, name!, state!, service_due_at? | I gym_id+state+service_due_at |
| gymops.maintenance | gym_id!, equipment_id!, work_type!, state!, completed_at? | I gym_id+equipment_id |
| coaching.assignment | gym_id!, trainer_id!, member_id!, state! | U gym_id+trainer_id+member_id; no implicit health consent |
| coaching.availability | gym_id!, trainer_id!, starts_at!, ends_at!, state! | I trainer_id+starts_at; no overlapping active slots |
| coaching.booking | gym_id!, trainer_id!, user_id!, slot_id!, state!, starts_at!, ends_at! | U slot_id for active booking; prevent overlap; cancellation policy O |
| coaching.conversation | gym_id!, participant_a!, participant_b!, state! | U gym_id+ordered participants; participant-only |
| coaching.message | gym_id!, conversation_id!, sender_id!, body!, sent_at!, moderation_state! | I conversation_id+sent_at; restricted retention |
| engagement.referral | referrer_id!, referred_id?, token_digest!, state!, qualifying_event_id? | U token_digest; U qualifying_event_id; no self-referral |
| engagement.reward_entry | user_id!, event_id!, reward_kind!, quantity!, state! | U event_id+reward_kind+user_id; not stored-value cash |
| engagement.achievement | user_id!, rule_code!, achieved_at!, rule_version! | U user_id+rule_code+rule_version; no coercive calorie awards |
| engagement.assistant_session | user_id!, state!, expires_at! | owner-only, minimal retention; no raw health prompts in telemetry |
| notification.preference | user_id!, category!, enabled!, local_time?, quiet_start?, quiet_end?, time_zone! | U user_id+category; separate marketing consent |
| notification.device | user_id!, platform!, encrypted_push_token!, token_digest!, state! | U token_digest; revoke on logout |
| notification.delivery | user_id!, category!, dedup_key!, due_at!, state!, attempt!, payload_ref? | U dedup_key; I state+due_at; generic lock-screen text |
| privacy.consent_grant | user_id!, grantee_id!, gym_id?, purpose!, scopes!, granted_at!, expires_at?, revoked_at? | I user_id+grantee_id+purpose; revocation checked live |
| privacy.request | user_id!, type!, state!, cutoff_date?, request_scope!, export_asset_id?, requested_at!, completed_at? | I state+requested_at; authenticated export/deletion; no duplicate active account deletion |
| privacy.audit_event | actor_id?, gym_id?, action!, resource_type!, resource_id?, result!, trace_id!, occurred_at! | I gym_id+occurred_at; append-only, redacted |
| reporting.gym_daily | gym_id!, local_date!, revenue_minor!, currency!, paid_orders!, active_members! | U gym_id+local_date+currency; no private health fields |
| reporting.user_daily | user_id!, local_date!, consumed_kcal?, active_kcal?, total_kcal?, completed_workouts!, coverage! | U user_id+local_date; derived and deletable |
| infra.outbox | event_id!, event_type!, schema_version!, aggregate_id!, tenant_id?, payload!, occurred_at!, published_at? | U event_id; I unpublished rows; no raw health data |
| infra.inbox | consumer!, event_id!, processed_at! | U consumer+event_id; same transaction as effect |
| infra.idempotency | principal_id!, operation!, key!, request_digest!, state!, response_ref?, expires_at! | U principal_id+operation+key; mismatch 409 |

### 2.6 ER diagrams and migration plan

```mermaid
erDiagram
  USER_ACCOUNT ||--o{ ROLE_ASSIGNMENT : has
  GYM ||--o{ ROLE_ASSIGNMENT : scopes
  GYM ||--o{ BRANCH : owns
  GYM ||--o{ PLAN : publishes
  PLAN ||--o{ PLAN_VERSION : versions
  PLAN_VERSION ||--o{ QUOTE : prices
  USER_ACCOUNT ||--o{ QUOTE : requests
  QUOTE ||--o| PURCHASE_ORDER : converts
  PURCHASE_ORDER ||--o{ PAYMENT_ATTEMPT : attempts
  PURCHASE_ORDER ||--o| MEMBERSHIP : grants
  USER_ACCOUNT ||--o{ MEMBERSHIP : holds
  GYM ||--o{ MEMBERSHIP : serves
  PURCHASE_ORDER ||--o{ REFUND : reconciles
  PURCHASE_ORDER ||--o{ LEDGER_ENTRY : posts
```

```mermaid
erDiagram
  USER_ACCOUNT ||--o{ FOOD_SCAN : owns
  FOOD_SCAN ||--o{ SCAN_ITEM : suggests
  FOOD_SCAN o|--o| MEAL : confirmed_as
  USER_ACCOUNT ||--o{ MEAL : logs
  MEAL ||--|{ MEAL_ITEM : contains
  FOOD ||--o{ NUTRIENT_VERSION : versions
  NUTRIENT_VERSION o|--o{ MEAL_ITEM : snapshots
  USER_ACCOUNT ||--o{ QUESTIONNAIRE : answers
  QUESTIONNAIRE ||--o{ WORKOUT_PLAN : informs
  WORKOUT_PLAN ||--|{ PLAN_DAY : schedules
  PLAN_DAY ||--o{ PLAN_EXERCISE : contains
  EXERCISE ||--o{ PLAN_EXERCISE : references
  USER_ACCOUNT ||--o{ WORKOUT_SESSION : completes
  WORKOUT_SESSION ||--o{ SET_LOG : records
  USER_ACCOUNT ||--o{ OBSERVATION : syncs
  USER_ACCOUNT ||--o{ DAILY_SUMMARY : aggregates
```

Flyway phases: V001 schemas and roles (deployment DBA bootstrap separately); V002 identity/tenancy and RLS; V003 media/catalogue; V004 commerce/membership/entitlement; V005 AI/nutrition; V006 workout/activity; V007 coaching/gymops; V008 engagement/notifications/privacy/reporting; V009 integration/operational indexes. Actual version numbers assigned once code begins; applied migrations immutable. Use `ddl-auto=validate`, never Hibernate auto-update outside disposable experiments. Expand–migrate–contract for incompatible changes, backup before destructive migrations, test clean install and upgrade. Companion SQL demonstrates core tables and owner-scoped RLS only; no production role grants, full table set or live payment implementation yet.

## 3. API conventions and inventory

Base `/api/v1`. JSON lowerCamelCase; UUID strings; ISO 8601 timestamps, IANA zone; dates `YYYY-MM-DD`; money integer minor units. RFC 9457 `application/problem+json` with stable code and trace ID. Authorization: OAuth2 bearer for mobile, secure admin BFF session + CSRF; current scope validated per request. Cursor pagination uses opaque signed or server-stored cursor, limit capped (proposal 50 default/100 max). Version/If-Match on mutable aggregates; 412 stale version. Idempotency-Key for checkout, confirm, sync batches and job creation; 409 on key/payload conflict. No idempotency key for reads. 202 + Location for async work; 429 Retry-After for quotas; 503 for transient dependency outage; no raw provider error or stack trace.

Legend: SELF adult account owner; PUBLIC published projection only; GYM specific tenant permission; PLATFORM restricted platform role; PROVIDER authenticated signed callback. All gym routes explicitly scope gymId. All `/me` routes derive user from authenticated subject, never from request body. Endpoint list is design inventory, companion OpenAPI covers first core vertical slices only.

| Method / path (after /api/v1) | Access | Request → response / behaviour |
|---|---|---|
| GET /me | SELF | profile, adult gate, entitlements |
| PATCH /me | SELF | displayName, locale, timeZone, theme + If-Match → profile |
| POST /me/adult-attestation | authenticated | age eligibility confirmation → status; actual verification policy open |
| POST /gyms | SELF | business details, evidence asset IDs → pending application 201 |
| GET /gyms | PUBLIC | query, city, cursor → published summaries |
| GET /gyms/{gymId} | PUBLIC | published listing + visible plans/offers |
| GET /platform/gym-applications | PLATFORM | state, cursor → review queue |
| POST /platform/gym-applications/{id}/decision | PLATFORM | APPROVE/REJECT, reason, version → state |
| PATCH /gyms/{gymId}/profile | GYM | listing details + version → draft |
| POST /gyms/{gymId}/branches | GYM | name/address/hours → branch |
| PUT /gyms/{gymId}/roles/{userId} | GYM | scoped role, expiry → assignment; cannot elevate self |
| POST /gyms/{gymId}/plans | GYM | title → draft plan |
| POST /gyms/{gymId}/plans/{id}/versions | GYM | amount/currency/duration/terms → immutable revision |
| POST /gyms/{gymId}/plans/{id}/publish | GYM | revision ID, version → visible plan |
| POST /gyms/{gymId}/offers | GYM | discount, validity, eligibility → offer |
| PATCH /gyms/{gymId}/offers/{id} | GYM | version + allowed changes → offer |
| POST /gyms/{gymId}/invites | GYM | expiry, use limit → one-time display token |
| POST /invites/redeem | SELF | raw token → gym link; no free membership grant |
| POST /gyms/{gymId}/reviews | SELF | rating, text → moderation state |
| POST /gyms/{gymId}/showcase | GYM | approved media asset ID → publication |
| GET /gyms/{gymId}/memberships | GYM | member list, filter, cursor → tenant records |
| POST /quotes | SELF | gymId, planVersionId, offerCode? → expiring server quote |
| POST /orders | SELF | quoteId → order + provider checkout parameters |
| GET /orders/{id} | SELF | verified order, checkout/fulfilment status |
| GET /me/orders | SELF | cursor → purchase history |
| POST /orders/{id}/refund-requests | SELF | reasonCode → request; no immediate guarantee |
| GET /orders/{id}/receipt | SELF | verified receipt/download link |
| POST /webhooks/razorpay | PROVIDER | exact raw signed body → durable acknowledgment |
| POST /webhooks/apple | PROVIDER | signed store payload → durable acknowledgment |
| POST /webhooks/google | PROVIDER | authenticated Pub/Sub delivery → durable acknowledgment |
| GET /me/memberships | SELF | membership states per gym |
| GET /gyms/{gymId}/settlements | GYM | reconciled transfer status; gated by provider approval |
| POST /me/store-purchases/verify | SELF | store, purchase proof → verified entitlement or pending |
| GET /me/entitlements | SELF | features, allowance, premium ad eligibility |
| POST /media/uploads | SELF/GYM | purpose, type, bytes, checksum, gymId? → scoped signed upload |
| POST /media/uploads/{id}/complete | owner | uploaded checksum → validation status |
| GET /media/assets/{id} | authorised | state, short-lived authorised read URL if ready |
| POST /food-scans | SELF | assetId → async scan |
| GET /food-scans/{id} | SELF | state, candidates, ranges, review version |
| POST /food-scans/{id}/confirm | SELF | reviewVersion, eatenAt, zone, items → confirmed meal |
| GET /foods | SELF | search, locale, cursor → versioned foods |
| POST /me/meals | SELF | mutationId, eatenAt, zone, items → manual meal |
| PATCH /me/meals/{id} | SELF | version + revised items → meal + totals |
| DELETE /me/meals/{id} | SELF | version → removal and aggregate rebuild |
| GET /me/meals | SELF | from, to, cursor → dated meals |
| GET /me/nutrition | SELF | from, to, groupBy → intake and macro series |
| GET /me/nutrition/suggestions | SELF | reviewed suggestions, sources; no treatment advice |
| POST /me/workout-questionnaires | SELF | goal, experience, weekdays, equipment, duration, constraints → revision |
| POST /me/workout-plans | SELF | questionnaireId → generated plan job |
| GET /me/workout-plans/{id} | SELF | version, seven days including rest, exercise IDs |
| POST /me/workout-plans/{id}/swaps | SELF | dayId, exerciseId, replacementId, version → validated revision |
| GET /exercises | SELF | equipment, muscle group, cursor → reviewed catalogue |
| GET /exercises/{id} | SELF | instructions, cautions, animation and licence attribution |
| POST /me/workout-sessions | SELF | mutationId, planDayId?, startedAt → session |
| PUT /me/workout-sessions/{id}/sets/{ordinal} | SELF | version, exercise, reps/load/duration → set |
| POST /me/workout-sessions/{id}/complete | SELF | endedAt, version → completed session |
| POST /me/activity/batches | SELF | batchId, observations, tombstones → accepted/rejected counts |
| PUT /me/goals/{metric} | SELF | target, unit, effective date, enabled → goal version |
| GET /me/progress | SELF | from/to/groupBy → intake, activity, coverage and goals |
| POST /me/hydration | SELF | mutationId, volumeMl, time → log |
| POST /me/measurements | SELF | kind, value, unit, time → log |
| POST /me/progress-photos | SELF | private assetId, capture time → photo record |
| POST /gyms/{gymId}/attendance/check-ins | SELF/GYM | signed rotating code, branch → verified check-in |
| POST /gyms/{gymId}/classes | GYM | slot, capacity, instructor → class |
| POST /gyms/{gymId}/classes/{id}/reservations | SELF | request → booked/waitlisted |
| DELETE /gyms/{gymId}/classes/{id}/reservations/me | SELF | cancellation → state and promotion event |
| POST /gyms/{gymId}/equipment | GYM | branch, name, service schedule → equipment |
| PATCH /gyms/{gymId}/equipment/{id} | GYM | state, due date, version → equipment |
| POST /gyms/{gymId}/trainer-slots | GYM | trainer, start/end → slot |
| POST /gyms/{gymId}/trainer-bookings | SELF | slotId → reserved booking |
| POST /gyms/{gymId}/conversations/{id}/messages | participant | text → message; no public access |
| POST /me/referrals | SELF | request → referral link |
| GET /me/rewards | SELF | verified reward history |
| POST /me/assistant/messages | SELF | sessionId?, question → guarded async answer |
| PUT /me/notification-preferences/{category} | SELF | enabled, localTime, quietHours → preference |
| POST /me/devices | SELF | push token, platform → device binding |
| GET /me/notifications | SELF | cursor → generic in-app notifications |
| POST /me/consents | SELF | grantee, purpose, scope, expiry → consent grant |
| DELETE /me/consents/{id} | SELF | revoke immediately |
| POST /me/exports | SELF | date range, categories → job |
| POST /me/deletion-requests | SELF | scope, cutoff, confirmation → job |
| GET /me/privacy-requests/{id} | SELF | state, authorised download if available |
| GET /jobs/{id} | SELF | generic job state, retry hint; no other user job access |
| GET /gyms/{gymId}/reports | GYM | date range, currency → aggregates |
| GET /platform/reports | PLATFORM | aggregate business metrics, no user health data |

### 3.1 Core payload examples (synthetic)

`POST /quotes` body: `{"gymId":"<uuid>","planVersionId":"<uuid>","offerCode":"DEMO"}`. Response: `{"id":"<uuid>","currency":"INR","baseMinor":150000,"discountMinor":10000,"taxMinor":0,"totalMinor":140000,"expiresAt":"2026-12-06T13:00:00Z"}`. The numbers are test data, not approved prices/taxes. `POST /orders` body `{ "quoteId":"<uuid>" }`; response `{ "id":"<uuid>","state":"PENDING","currency":"INR","totalMinor":140000,"providerOrderId":"order_test_example" }`. Client never supplies final money.

`POST /food-scans` body `{ "assetId":"<uuid>" }`; 202 `{ "id":"<uuid>","jobId":"<uuid>","state":"QUEUED" }`. Scan result: `{ "state":"REVIEW_REQUIRED","reviewVersion":1,"items":[{"label":"dal","foodId":"<uuid>","minGrams":100,"maxGrams":200,"uncertainty":"PORTION_UNKNOWN"}] }`. Confirm with `{ "reviewVersion":1,"eatenAt":"2026-12-06T12:00:00Z","timeZone":"Asia/Kolkata","mealType":"LUNCH","items":[{"nutrientVersionId":"<uuid>","grams":150}] }`. Backend computes all nutrient values; returns confirmed meal ID and total. Manual/unknown food may supply user-entered label values through a separate validated manual-item DTO; not accepted as model-authoritative data.

`POST /me/workout-questionnaires` body `{ "goal":"GENERAL_FITNESS","experience":"BEGINNER","weekdays":[1,3,5],"equipment":["BODYWEIGHT"],"durationMinutes":30,"limitationFlags":[] }`. Plan returns exactly 3 workout days and 4 recovery/rest days. If unsafe/unsatisfiable, return reason and request revised constraints; no fabricated exercise IDs.

Problem example: `{ "type":"about:blank","title":"Conflict","status":409,"code":"IDEMPOTENCY_PAYLOAD_MISMATCH","traceId":"trace-example" }`. Error codes: GYM_NOT_VERIFIED, FORBIDDEN_SCOPE, QUOTE_EXPIRED, PAYMENT_PENDING, MEDIA_NOT_READY, AI_QUOTA_EXCEEDED, SCAN_REVIEW_STALE, UNSATISFIABLE_PLAN, HEALTH_SYNC_DENIED, RETENTION_WINDOW_EXCEEDED. Use 404 for inaccessible individual private objects to avoid existence leakage, 403 for known role/action denial, 422 for semantically invalid payload. Never claim payment success from client data.

## 4. Identity, authorisation and tenancy

Keycloak authenticates; the backend maps `(issuer, subject)` to internal UUID. Mobile uses authorisation code + PKCE; refresh tokens in OS secure storage. Admin React uses backend-for-frontend session, HttpOnly Secure SameSite cookies and CSRF token. Verify issuer, audience, signature, expiry, account status, adult gate and current permissions. MFA for all privileged identities. Tenant switching changes route scope, not global role. Platform staff do not get unrestricted health access.

| Action | Platform | Gym owner | Staff | Trainer | Adult user |
|---|---|---|---|---|---|
| Approve/suspend gym | permitted, audited | no | no | no | no |
| Own gym plan/offers/media | moderation only | yes | delegated | no by default | public read |
| Grant gym roles | support restricted | own gym, bounded | no | no | no |
| Own gym roster/payments | restricted support | yes | delegated read | assigned roster only | own purchases |
| Attendance/class ops | support restricted | yes | delegated | delegated | own booking/check-in |
| Settlement details | finance role | own gym | no by default | no | no |
| Fitness/nutrition data | no routine access | no | no | only explicit active consent & assignment | own only |
| Consent / export / delete | no impersonation | no | no | no | own only |
| Exercise catalogue publishing | content reviewer | no | no | propose only | read |

Permissions examples: GYM_VERIFY, PLAN_WRITE, OFFER_WRITE, MEDIA_PUBLISH, MEMBERSHIP_READ, FINANCE_READ, ATTENDANCE_WRITE, CLASS_MANAGE, TRAINER_ASSIGN, CONTENT_REVIEW. Deny by default. All mutations validate permissions and tenant relation; no user-supplied role claims. Revoke grants immediately at backend. Personal record access validates owner or explicitly consented grantee for narrowly permitted read methods. Scope media signing separately; signed URLs expire quickly, cannot be retrospectively revoked once issued until expiry, and never use public CDN for private assets. Privacy export requires step-up authentication.

Database RLS: separate migration owner, non-owner runtime roles without BYPASSRLS; enable and force RLS on scoped tables, default deny. Set verified context transaction-locally with bound `set_config('app.user_id', ..., true)` and `app.gym_id`; clear on transaction end. SQL draft includes private owner examples only, no privileged cross-user bypass. Implement service-specific tenant policies with authoritative role assignment, separate reviewed worker/provider roles and consented projection APIs. Do not grant blanket table access to a worker or administrator. Test using actual runtime roles, not superuser. Parameterised SQL; RLS is defence in depth, not protection against arbitrary SQL execution by the backend role.

## 5. Commerce transactions and state machines

```mermaid
sequenceDiagram
  actor U as App user
  participant B as Checkout backend
  participant D as PostgreSQL
  participant P as Gateway
  U->>B: POST quotes / orders + key
  B->>D: TX1 reserve quote/offer, persist pending order
  B->>P: Create provider order with stable reference
  P-->>B: provider order ID
  B->>D: TX2 bind provider ID
  B-->>U: Checkout parameters
  U->>P: Complete checkout
  P->>B: Signed webhook (may repeat)
  B->>D: TX3 persist verified inbox event
  B-->>P: 2xx after durable acceptance
  B->>P: Fetch canonical state if needed
  B->>D: TX4 lock order, verify capture, grant membership, post outbox
  U->>B: GET order status
  B-->>U: Verified payment and membership
```

Order transitions: CREATED → PENDING → PAID; CREATED/PENDING → CANCELLED or FAILED only after canonical terminal verification. A failed attempt does not necessarily fail an order. Unknown provider timeout remains pending and reconciles; don't create a second charge blindly. Late verified capture on a locally cancelled/failed order triggers an exception queue, canonical reconciliation and explicit fulfilment/refund decision; never silently discard paid money. PAID stays historical even after refund. Payment attempt states INITIATED, AUTHORIZED, CAPTURED, FAILED. Refund REQUESTED, PROCESSING, SUCCEEDED, FAILED; dispute OPEN, WON, LOST; settlement PENDING, TRANSFERRED, SETTLED, FAILED, REVERSED. Membership ACTIVE only after capture, then EXPIRED, CANCELLED or REVOKED per approved policy. Scheduled expiry is idempotent; access checks also compare ends_at directly. Renewal and same-gym overlap remain business decisions; test multi-gym memberships independently.

Webhook adapter validates raw HMAC before parsing, rejects invalid signature, dedupes provider/account/event ID, retains digest, and enqueues durable inbox processing. Never trust arrival order or use client success as fulfilment. Validate merchant, amount, currency, reference, captured status and order identity. Unique source_order_id guarantees one membership per order. Lock quote/offer counters and payment/order rows in a fixed order. Keep remote I/O outside transactions. Reconcile unresolved captures, refunds, transfer reversals and restored DB state against provider canonical records. Ledger groups balance to zero by currency; no in-app wallet. Refund limits, invoice/tax ownership, commission, gateway KYC and payout cadence are launch blockers. Store subscription adapter verifies Apple/Google transaction chains with environment separation; entitlement reflects expiry, revocation, grace as provider verified; ad suppression derives from backend entitlement. Never send health data to ads or payment metadata.

## 6. AI job processing and nutrition

```mermaid
sequenceDiagram
  participant M as Mobile
  participant B as Backend
  participant O as Private storage
  participant W as Job worker
  participant A as FastAPI model
  M->>B: Request scoped upload intent
  B-->>M: Signed upload URL + asset ID
  M->>O: Upload bounded media
  M->>B: Complete upload
  B->>O: Verify metadata/checksum, quarantine and scan
  M->>B: POST food-scans
  B-->>M: 202 scan + job ID
  W->>B: Claim queued job and reserve lease
  W->>A: Private inference request + authorised media
  A-->>W: Structured candidate foods and ranges
  W->>B: Fenced completion, match catalogue
  M->>B: GET scan, review and correct
  M->>B: Confirm items and portions
  B-->>M: Confirmed meal and computed nutrients
```

Job states: QUEUED → RUNNING → REVIEW_REQUIRED/SUCCEEDED/FAILED/CANCELLED. Retry RUNNING → QUEUED on transient failure with bounded exponential backoff + jitter. Claim via SELECT FOR UPDATE SKIP LOCKED in short transaction, update lease_token UUID and attempt, commit before inference. Heartbeat renews matching lease; completion requires current token, RUNNING state, live owner and no deletion marker. Reaper invalidates stale token, requeues or marks exhausted. Worker timeout does not create a meal. Quota reservation and job creation atomic, with explicit release/consume policy and idempotent reconciler. Cancelled/deleted account prevents result commit. Limit input bytes/duration/frame count, resolution, tokens and queue depth via config, validate MIME from actual bytes, strip metadata, disallow arbitrary URLs, use private network and scoped credentials, discard temp files. No raw food photos or prompts in logs; no training on private uploads by default.

FastAPI private contract draft: POST /internal/v1/inference/food; authentication service credential or mTLS; request `jobId`, `attemptToken`, `taskVersion`, `modelVersion`, `media` (approved object reference or short-lived allowlisted URL), `locale`, `maxFrames`; result `jobId`, `attemptToken`, `modelVersion`, `items` [{label, candidateAliases[], minGrams?, maxGrams?, uncertaintyReason}], `warnings[]`. No DB access, no user identity beyond pseudonymous job ID, no unapproved tools. Reject invalid schema, unbounded candidates, invalid numeric range or model output that resembles instructions. A second endpoint `/internal/v1/inference/workout-rank` takes eligible exercise IDs and constraints, returns IDs/rationale only. `/health/live` and `/health/ready` private. Use 422 invalid input, 429 concurrency limit, 503 model unavailable; inference transport timeouts benchmarked. Qwen candidate as HLD, licence review and benchmark required; model interface allows deterministic stub in CI and local native runtime outside Docker.

Meal confirmation TX: lock scan and verify reviewVersion, owner, reviewable state and no existing confirmed meal; validate chosen nutrient versions and grams/manual labels; use decimal multiplication grams × per-100g / 100; snapshot amounts rounded under published policy (proposal 3 decimals storage, rounded UI); sum stored item values; insert meal/items, mark scan confirmed and outbox MealConfirmed. Duplicate key returns same meal; same scan second confirmation returns existing meal or conflict if changed. Edit uses version; delete emits recompute event. Day totals recalculate from confirmed meals, not accumulated floating point; mark projection freshness. Hidden oil, cooking methods and portion uncertainty displayed; never promise exact calories. Manual logging available without AI.

## 7. Workout planner, activity and notifications

Workout plan workflow: validate adult, goals, experience, explicit weekdays, equipment, session duration and optional limitation flags. Determine approved template split, filter expert-reviewed exercises and valid licences, enforce duration, recovery, volume, difficulty and equipment rules; optional model ranks candidates, never invents exercise IDs. Validate result again, otherwise deterministic fallback or UNSATISFIABLE_PLAN. Store questionnaire revision and policy version, seven day entries (workout vs recovery), exercise snapshot including asset revision, ordered sets/reps/time/rest. Only requested workout days; swaps use same safety validator and create new revision, never overwrite completed history. Plan approval, exercise licence expiry and withdrawal handled by catalogue replacement and safe fallback; never distribute an expired restricted asset. Review clinical red flags and defer affected exercise rather than generate treatment or rehabilitation. User has rest days and no compensatory exercise prompts.

Health sync: native HealthKit/Health Connect client with granular permissions; record source identifiers, source intervals, revision/tombstones, metric and unit. Authenticate each batch; upsert only newer version for same source record; reject impossible ranges and unsupported metric; handle deletion tombstones. Cross-device overlap: prefer configured authoritative aggregate per metric/interval (e.g. native deduplicated aggregate when available), never sum raw overlapping sources; manual estimates marked separate and reconciled. Steps, active energy and total expenditure are distinct. Rebuild affected days on late records and time-zone corrections; store localDate/timeZone used, daylight saving boundary tested; no data represented null/UNKNOWN, not 0. Rolling window uses user-local calendar date, last 12 months with agreed inclusive boundary; older records excluded from active charts; archive/export/delete policy remains configurable pending approval. Never use health data for targeted ads.

Notification engine: opt-in category; check active-calorie goal only at chosen cutoff and only if current reliable day coverage, eligible rest-day policy and current version of goal. If below goal, send one neutral reminder (no demands to burn extra calories); if stale/unknown, optional sync reminder instead. Dedup key `userId:category:localDate:goalVersion` plus cap one calorie-target message per local day; respect quiet hours, snooze, disabled categories, account deletion and preferences immediately before sending. Membership expiry/payment events separate from marketing; token rotation, FCM/APNs invalid token pruning and bounded delivery retries. Generic notification text, details only behind auth.

## 8. Other modules and concurrent invariants

QR: branch-scoped signed rotating token with expiry and nonce; do not encode health or full membership data; verify current membership and branch, consume single-use check-in challenge under uniqueness; gym shared rotating code can be reused by different users, so nonce uniqueness must be scoped to user/branch or separate per-user challenge. No location assertion without consent. Class booking: lock session, check capacity and eligible membership, insert unique reservation or waitlist; cancellation and promotion in same transaction, notification outbox. Trainer booking: lock slot and check trainer/user conflicts, prevent overlapping bookings via exclusion constraint or serialized schedule; payment terms if later monetised not assumed. Trainer assignment never implies health access; consent scopes, expiry and revocation checked every read. Chat limited to participants, moderation/report/block controls and retention policy. Equipment maintenance states AVAILABLE, OUT_OF_SERVICE, UNDER_MAINTENANCE; audit state change. Referral awards only after verified qualifying event, dedup and anti-self-referral; rewards noncash unless separate legal approval. Assistant limited to vetted fitness/nutrition guidance, safe fallback, no diagnoses or health-data advertising.

## 9. Privacy, lifecycle and data export

Personal records private by default, user can grant revocable specific read scopes to assigned trainer if enabled. Export async with step-up auth, explicit scope/date range, CSV/JSON manifest and optional media, private download expiry. Deletion state REQUESTED → PROCESSING → COMPLETED/PARTIAL_FAILED; revoke active grants, disable access for account deletion, invalidate sessions, cancel jobs and fence completions, purge selected private data/derived projections/media and cached clients, propagate owning-module delete commands with idempotent acknowledgments. Do not delete financial records where law requires retention; isolate and minimise them. Preserve deletion tombstone in minimal separate registry for backup restore reconciliation; do not resurrect deleted user data. Document backup expiry and limited exceptions to user. For older fitness data, prompt export/delete; archive only with explicit choice and lawful retention. Default when no choice, exact archive duration, financial retention, media lifetime and backup expiry are open decisions. No indefinite silent retention; production requires approved policy. Age gate adults-only at launch; teenage data handling deferred.

## 10. Observability, local development and delivery

Local Mac M5 16GB: run PostgreSQL/Keycloak/object storage via Docker Compose ARM64 images where available, Spring Boot and Flutter natively, FastAPI and quantised models natively, use mock payment/store/push/AI adapters. Avoid running all memory-intensive services concurrently; benchmark before selecting model. Docker profiles `core`, `ai-mock`, `observability`, `full`; no live credentials. Environment example uses placeholders; production secrets via secret manager, never in Git. Exact versions pin and dependency lockfiles in foundation. Structured redacted logs with traceId; metrics request latency/error, queue age/depth, lease expiry, payment unmatched counts, model failure/abstention, storage bytes, notification failures. No high-cardinality user IDs or health labels in metrics. Liveness only process; readiness checks dependencies; alert on reconciliation lag. Backups encrypted, restore test, deletion replay, payment re-reconciliation. SLO candidates p95 ordinary API <500 ms at defined load, availability 99.5%, RPO 24h/RTO 4h; not measured or approved. Production capacity and recurring spend determined from pilot and AI cost per scan; no guaranteed free production.

## 11. Verification plan and traceability

| PRD IDs / area | Required acceptance and negative tests |
|---|---|
| GYM-01–09 | unapproved gym hidden and cannot sell; invitation expiry; cross-tenant plan/media/membership IDs rejected; immutable plan version; multiple gyms independently; moderation |
| PAY-01–05 | quote tampering, expired quote, duplicate webhook (concurrent), wrong signature/account/currency/amount, out-of-order event, client success without capture, timeout reconciliation, one membership per order, partial refund over limit rejected, store restore and revoke |
| MON-01–02 | free vs premium ad gating, no health SDK payload, atomic quota under concurrency, no quota leak on cancelled job according to policy |
| NUT-01–06 | invalid MIME, oversized upload, private object leakage, repeated video frame dedup, ambiguous portion/manual fallback, stale scan confirmation, duplicate mutation, exact decimal totals, edit/delete projection |
| WRK-01–06 | 1–7 requested days, correct equipment, missing animation/licence, unsafe constraints, nonexistent exercise ID, deterministic fallback, revision preserves history, trainer review |
| FIT-01–03 | duplicate and overlapping sources, late revision, tombstone, local date and DST, no-data vs zero, active vs total separation, one-year boundary |
| NOT-01–02 | target reached/below/stale, quiet hours, rest, opt-out before dispatch, dedup across retries, generic push, token invalidation |
| DAT-01–02 | user-only export, revocation, deletion racing AI completion, derived and media removal, backup restore tombstone, financial retention exception |
| Additional scope | class capacity concurrency, trainer double-booking, QR replay, referral replay, chat participant isolation, equipment permissions |
| NFR | OWASP-oriented security tests, dependency/secret scanning, load, backup restore, accessible light/dark flows, actual Android/iOS devices and store sandboxes |

JUnit/Mockito for domain units, Testcontainers PostgreSQL for migration/RLS/locking, Spring Modulith verify for dependency graph, contract tests for OpenAPI and providers, pytest schema and model tests, Flutter widget/integration tests and web Playwright. CI: build, format/lint, unit, migration clean/upgrade, integration, contract validation, security scan, package immutable artifact. AI eval held-out consented/licensed data including Indian food, mixed meals, weighed portions, variable oil, frames duplicates, measure precision/recall, coverage, calorie error/bias, latency and memory; no launch without agreed thresholds. Expert review workout catalogue and nutrition safety; fail launch gate on high/critical vulnerabilities. No actual tests run on application code at this stage.

## 12. Implementation backlog and unresolved decisions

| Internal milestone | Deliverable / exit criterion |
|---|---|
| F0 foundation | Git monorepo, pinned versions, Compose profiles, Java/Flutter/React/Python skeletons, health checks, CI, AGENTS.md; local smoke tests |
| F1 identity/tenancy | login, adult gate, verification, role boundaries, RLS tests, admin route |
| F2 marketplace/media | published listings, plans/offers/invites, private/public upload, moderation |
| F3 commerce | fake provider then sandbox, quotes, order state, webhook/reconciliation, membership, digital entitlement |
| F4 nutrition/AI | food catalogue, private scans, job lease/quota, manual confirm and daily totals; local model benchmark |
| F5 workout | reviewed catalogue, animations, questionnaire, deterministic plans, session history |
| F6 activity | sync/manual, goal and dashboard, 12-month reports, notifications |
| F7 additional | trainer/class/attendance/equipment/rewards/chat, approved optional modules |
| F8 privacy/quality | export/delete, security, accessibility, model/content validation, closed beta, budgets and store review |

Internal increments are not public MVP; launch only after all approved scope passes. Remaining decision gates: brand/trademark and jurisdiction; provider eligibility, fees/commission/tax/refund/same-gym renewal rules; premium prices/quotas/ad network; content and dataset licences; AI model runtime/device split and production budget; exact age verification and retention defaults; supported device matrix, model acceptance thresholds, support ownership. Proposals in this LLD (UUID strategy, schema names, API naming, one-review policy, storage precision, pagination, internal boundaries) are technical choices subject to implementation review, not new business approvals. No production account, repository, payment gateway, or code deployment created by this design.

## 13. Reference material

- Formivaro PRD v1.0 and HLD v1.0 (project baseline).
- PostgreSQL row security: https://www.postgresql.org/docs/17/ddl-rowsecurity.html
- PostgreSQL SELECT locking: https://www.postgresql.org/docs/17/sql-select.html
- HTTP problem details: https://www.rfc-editor.org/rfc/rfc9457.html
- Razorpay webhook validation: https://github.com/razorpay/markdown-docs/blob/master/webhooks/validate-test.md
- OpenAPI specification: https://spec.openapis.org/oas/v3.1.0.html
- Spring Modulith: https://docs.spring.io/spring-modulith/reference/
- Apple review guidelines: https://developer.apple.com/app-store/review/guidelines/
- Google Play payments: https://support.google.com/googleplay/android-developer/answer/9858738

Review external provider, store and legal requirements again before launch; this design is not certification of compliance.
