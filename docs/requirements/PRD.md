# Formivaro — Product Requirements Document

**Version:** 1.0 | **Date:** 6 December 2026 | **Status:** Requirements baseline; pending decision approval

**Working name:** Formivaro (form + vitality-inspired coined name). Alternatives: Veylora Fit, Formivaro Fitness. No name is approved or legally cleared. A preliminary web search did not surface an exact Formivaro fitness match, but this is not a trademark, domain or app-store availability check. Complete clearance before branding or registration.

## 01 / Product definition and scope

**Vision.** A shared Android and iOS application connecting adults to independent gyms, enabling online membership purchase and supporting personal fitness through food recognition, nutrition logging, activity tracking and tailored weekly workout plans. Gym administrators manage offers, plans and showcase media; the platform administrator verifies gyms. The product is for general wellness, not medical diagnosis or treatment.

**Requirement status:** C = confirmed directly by the user; R = recommended detail awaiting approval; O = unresolved choice; F = future release. R items are not contractual launch scope until approved. All C requirements and subsequently approved R items must pass acceptance before public launch; incremental internal builds are permitted. No public MVP is assumed.

**Confirmed baseline**
- Android and iOS shared branded app; multiple independent gyms, self-registration and Super Admin verification; discovery and invitation; multiple active gym memberships per user; online payments only.
- Gym admins can upload plans, offers and showcase videos. Users can pay from the app. Free adult users see ads; premium users are ad-free; no health-data targeting.
- Food photos and short videos estimate calories; calorie tracking and suggestions; configurable burned-calorie target alerts; maximum one year of active fitness history; export/delete older data according to user preference.
- Questionnaire-based exercise plans with exercise names and animated demonstrations, scheduled on selected weekly days. Original and commercially licensed exercise content.
- Adults only at launch; English at launch with multilingual architecture; light and dark modes. White-label and teenage support later.
- AI-assisted development; Java Spring Boot backend; open-source AI models; minimise infrastructure costs; build all approved features before launch; initial user count undecided.

**Scope reconciliation.** The original functional questionnaire submission is unavailable. Previous assistant proposals (web admin, independent non-member fitness use, trainer/staff roles, Indian-first geography, commission revenue, health integrations and additional fitness/gym modules) are not direct user confirmations; they are R/O below. Final answers supersede older conflicting summaries. Product owner approval is required for remaining decisions.

**Success outcomes (R).** A verified gym can publish and sell a plan; a user can discover/join more than one gym; a user can confirm a food estimate and log it; a user can generate and follow a weekly plan; fitness history and alert preferences remain under user control. Numeric adoption, revenue and accuracy targets remain O.

## 02 / Actors, access and journeys

| Actor | Permissions / responsibility | Status |
|---|---|---|
| Platform Super Admin | Review gym applications, approve/reject/suspend, audit decisions; restricted operational support | C for verification; R for suspension/support controls |
| Gym administrator | Manage own gym plans, offers, videos and related membership operations; no default access to personal fitness data | C for content; R for operations and access design |
| Adult user | Discover/join gyms, pay, manage multiple memberships, track nutrition/activity, create plans and manage privacy | C |
| Independent non-member | Fitness features without buying a membership | R; confirm access policy |
| Gym staff / trainer | Delegated operational roles and consent-scoped coaching access | R; not enabled by default |

**Identity and access (R).** One global account with separate gym membership and tenant-role relationships. Explicitly distinguish a customer membership from permission to administer a gym. Authenticate every privileged operation; enforce tenant context server-side, least privilege, admin MFA and audited changes. Deny cross-tenant reads or writes, including media, exports and reports. Login methods, age verification process and web/mobile admin interface remain O.

**User journeys (C capability; R detailed flow)**
- J01 Gym owner: register → submit gym information → Super Admin review → verification → publish plan, offer or video → receive online purchases.
- J02 Member: create adult account → discover gym or redeem invite → review terms and price → online checkout → verified payment → membership activation → view receipt. Repeat for another gym without invalidating existing memberships.
- J03 Nutrition: capture/upload photo or short video → estimate → review foods and portions → confirm meal → daily totals and suggestions → view history or export/delete.
- J04 Workout: complete fitness questionnaire → select available days → receive named exercises with animations → follow plan → log completion if approved → revise plan as circumstances change.
- J05 Activity: set an active-burn goal → log or import activity by approved methods → evaluate target using known data → receive opt-in reminder → change or pause target.

**Permission boundaries (R).** Gym administrators see membership, purchase and operational details for their own gym only. Personal nutrition, weight, activity and workout history are private by default; trainer sharing, if approved, is explicit, purpose-limited, revocable and auditable. Super Admin has no routine health-data access. Support access, if needed, is scoped, time-limited and audited. Ad systems receive no health information or derived health segments.

**UX requirements.** English UI and both themes (C); accessible labels, scalable fonts, screen-reader navigation, sufficient contrast, captions/transcripts for instructional videos, reduced-motion support and clear offline/error states (R). Preserve user-selected theme. Store translatable text separately; support locale-aware dates, time zones, currency and units; do not embed English text in animations (R).

## 03 / Gym marketplace and administration

Each ID is traceable to acceptance criteria. C labels apply to the capability; detailed operational rules and proposed acceptance tests are R unless explicitly confirmed.

| ID / status | Requirement and proposed acceptance test |
|---|---|
| GYM-01 C | Gym self-registration and Super Admin verification. Applicant submits gym details; reviewer can approve or reject with reason. Unverified gyms cannot publish publicly or accept new purchases. |
| GYM-02 C | Gym discovery and invitation. Users can find eligible gyms and join via valid invite; expired, revoked or wrong-gym invitations fail. Search by name/location and filters are R; location permission must be optional with manual search. |
| GYM-03 C | Plans: gym admin creates and uploads membership plan information. R fields: title, price, currency, duration, benefits, terms, effective dates, publication status. Purchase uses a versioned price/terms snapshot. |
| GYM-04 C | Offers: admin publishes offers. R fields: eligibility, validity, discount, terms and usage limits. Expired offers cannot be applied; show the final price before payment. Stacking policy O. |
| GYM-05 C | Showcase videos: admin uploads media and publishes to own gym profile. R controls: file type/size limits, access checks, scanning, transcoding, moderation, captions and removal. Failed uploads do not publish. |
| GYM-06 C | Multiple memberships: user can maintain memberships at distinct gyms; one gym's expiry cannot change another gym's membership. Overlapping plans within one gym are O. |
| GYM-07 R | Membership administration: list/search own members, status, expiry and transactions; record no cash or offline UPI payments. Membership status derived from verified payment and approved lifecycle rules. |
| GYM-08 R | Gym profile and dashboard: display address, hours, facilities, photos, published plans, aggregate membership and revenue counts. No exposure of another tenant or personal health details. |
| GYM-09 R | Platform moderation: report content, review complaints, suspend publication/new sales while preserving existing member records and lawful support/refund access. |

**Proposed lifecycle.** Gym: draft → submitted → under review → approved or rejected → suspended (if warranted). Plan: draft → published → retired. Membership: pending payment → active → expired/cancelled/refunded as applicable. Final pause, renewal, refund and suspension rules are O. Payment status and membership status must remain distinct. Audit changes with actor, tenant, timestamp and reason.

**Content handling (R).** Only authorised admins may publish to their own gym. Private documents and unprocessed uploads must not be public. A gym's media must be rights-cleared; establish a takedown/report procedure. File limits, video length and moderation SLA await approval. Branch support and public reviews/ratings are proposed extensions, not requirements.

## 04 / Commerce and monetisation

| ID / status | Requirement and proposed acceptance test |
|---|---|
| PAY-01 C | Online membership payment within the app; no cash or offline payment capture. Display gym, plan, final total, currency, tax/fees where applicable, and terms before checkout. |
| PAY-02 R | Server creates order and validates signed gateway callbacks/webhooks; duplicate or out-of-order events cannot create duplicate entitlements. Failed/cancelled checkout leaves membership inactive; reconciliation resolves ambiguous states. |
| PAY-03 R | Order history, downloadable receipt, refund request and payment support; refund/dispute status reflects verified gateway events. Tax invoice issuer and refund responsibility O. |
| PAY-04 R | Separate gym commerce and premium digital entitlements. Store purchases verified server-side; restore purchases; handle expiry, cancellation, billing retry and refund/revocation. |
| PAY-05 O | Settlement and commission model not approved. Recommend a regulated marketplace payment provider with gym-linked accounts and automated split settlement if commission is adopted, subject to approval and onboarding. |
| MON-01 C | Free adults see ads; premium users are ad-free. Never use health data or health-derived segments to target ads. Verify that premium entitlement suppresses ads across all app screens. |
| MON-02 O | Premium AI packaging. Recommend free basic tracking/planning, capped free AI scans and a paid monthly AI allowance with disclosed limits, instead of promising unlimited compute. Prices, quotas and entitlements remain O. |

**Payment policy and provider proposal.** If India is confirmed as the first market, evaluate Razorpay (including Route for marketplace settlements). Prefer gateway-managed funds rather than a platform wallet. Provider approval, gym KYC, merchant-of-record, GST/invoice treatment, commission percentage, settlement delay, refund/chargeback allocation and reconciliation are launch dependencies. No automatic commission is assumed.

**Store billing.** Physical gym memberships and other real-world services generally use external payment methods; paid digital app functionality generally uses Apple/Google billing unless a relevant exception or regional program applies. Separate products and checkout routes; revalidate store policies and market-specific eligibility before submission [S1, S2]. Do not implement a universal Razorpay checkout for all items.

**Advertising safeguards (R).** Start with contextual/non-personalised ads only; no health or location-derived targeting, no health fields in SDK payloads, no ads in food-analysis or workout safety flows, and appropriate consent/controls. Verify SDK collection, event payloads and network traffic. Ad network, placement, frequency and commercial terms O. Health platform restrictions apply [S1, S3].

## 05 / AI food recognition and nutrition

| ID / status | Requirement and proposed acceptance test |
|---|---|
| NUT-01 C | Accept food photo or short video and estimate calories. R pipeline: validate upload, remove unneeded metadata, sample video frames, recognise distinct foods, estimate portions, match nutrition data and return editable results. |
| NUT-02 R | Show food item, portion/unit, estimated calories, uncertainty and optional macros. User can add/remove foods, change quantities and cooking details; recalculation uses a validated nutrient lookup, not free-form AI arithmetic. |
| NUT-03 C | Track calorie consumption and provide suggestions. R: confirmed meals appear in dated daily totals; add/edit/delete updates totals idempotently. Distinguish estimates from user-entered or labelled values. |
| NUT-04 R | Provide manual logging, searchable foods, saved meals and meal types to support low-confidence recognition and offline/failure cases. Barcode and voice logging are separate proposed extensions. |
| NUT-05 R | Nutrition recommendations use user goals, adult profile and dietary preferences if supplied. Avoid medical treatment claims, extreme restriction and moralising foods; allow users to dismiss recommendations and disable calorie features. |
| NUT-06 R | Asynchronous analysis with pending/success/needs-review/failed states. Retrying a job does not duplicate a meal; failed or low-confidence scan falls back to manual entry. A result is not saved as a meal without confirmation. |

**Estimation contract (R).** AI detects candidate foods and portions, with confidence/uncertainty. It cannot establish exact weight, hidden oil, ingredients or calories from pixels alone. Ask for serving count, cooking method or reference object where necessary. Calculate nutrients from a versioned food-composition record and confirmed portion. Mark unsupported dishes as uncertain, not zero calories. Deduplicate food instances across video frames; do not interpret every frame as a new serving.

**Data strategy (R).** Evaluate USDA FoodData Central and legally reusable regional food-composition data; Indian dish/recipe coverage if India is selected. Validate licences, attribution, units, cooked/raw distinctions, serving conversions and recipe assumptions. Keep food reference and model versions with each estimate; user correction must not train models without separately approved consent.

**Model strategy (C/R).** Open-source AI is confirmed. Recommended: benchmark small vision-language models under commercially suitable licences; use a separate deterministic nutrition service and structured schema validation. No model or exact accuracy claim is approved. Benchmark mixed dishes, poor lighting, overlapping foods, repeated video frames and varied portions against labelled/weighed meals; measure food recognition, calorie error, uncertainty, latency and cost per scan. Thresholds and benchmark dataset require approval before launch.

## 06 / Workout planning and exercise content

| ID / status | Requirement and proposed acceptance test |
|---|---|
| WRK-01 C | Questionnaire-based personalised plan generation. R inputs: adult age, goals, experience, equipment, available days, session time, preferences and optional limitations. Reject missing essential inputs with clear guidance. |
| WRK-02 C | Build a weekly plan for the days selected by the user. If user selects three days, schedule three workout days, not four; identify recovery days. Validate incompatible equipment, duration and constraints before returning plan. |
| WRK-03 C | Each exercise has a name and animated demonstration. R metadata: stable exercise ID, muscle groups, equipment, difficulty, instructions, cautions, sets/reps or duration, rest and alternatives. No invented exercise or broken asset link. |
| WRK-04 C | Use original and licensed content. R: asset register records author, licence, commercial/mobile use, attribution, expiry and review status; unlicensed assets cannot publish. |
| WRK-05 R | View and regenerate plan, substitute eligible exercises, record workout sets/reps/duration/completion, preserve historical plan versions. User confirms modifications; plan changes do not rewrite completed workouts. |
| WRK-06 R | Safety: validated exercise library, recovery constraints, conservative progression, beginner alternatives, injury/limitation filters and escalation when input indicates medical clearance is appropriate. No diagnosis or rehabilitation prescription. |

**Plan-generation approach (R).** Generate from a curated exercise library and approved templates; rule engine selects safe schedule, workload and progression, and optional local language model explains or personalises within constraints. Validate structured output before saving. If constraints cannot be met, explain and request changes instead of forcing a plan. No automatic increase in volume based solely on missed calorie targets.

**Example, not a prescribed plan.** If an adult selects Monday, Wednesday and Friday, a possible output is three full-body or split sessions based on experience and available equipment, with rest/recovery between sessions. Each day displays named exercises, animations, instructions, suggested sets/rest and estimated time. The actual exercise prescription depends on questionnaire answers and validated rules.

**Content standard (R).** Exercise animation must demonstrate controlled movement and correct setup, include written alternatives and accessible pause/replay; exercise library reviewed by qualified fitness professionals before launch. Prefer efficient reusable animation/video assets over runtime generative exercise videos. Trainer review and exercise catalogue size are O.

## 07 / Activity tracking, reminders and data control

| ID / status | Requirement and proposed acceptance test |
|---|---|
| FIT-01 C | Track calories and burned-calorie goal. R: separate food intake, active energy and total energy expenditure (if available); clearly label estimated vs imported values. Avoid subtracting active burn alone as total daily expenditure. |
| FIT-02 R | Manual exercise activity entry as fallback; optional Apple HealthKit and Android Health Connect integrations require approval. Consent, revocation, deduplication, source priority, time zone and late sync handling are required if integrated. |
| FIT-03 C | Track up to one year. R: rolling 12-month active reporting window with daily/weekly/monthly/yearly summaries; define boundary by user-local date and avoid double counting. Charts show missing days distinctly from zero. |
| NOT-01 C | Notify when burned calories are below the selected goal. R: opt-in reminders at user-selected time, quiet hours, frequency cap, snooze and pause. If data is missing/stale or day incomplete, do not imply failure or demand exercise. |
| NOT-02 R | Membership expiry, payment updates, plan reminders and gym offer notifications. Separate transactional and marketing preferences; no sensitive details in lock-screen text by default. |
| DAT-01 C | Allow users to export and delete older fitness data according to preference. R: configurable export/delete workflow, authenticated request, downloadable portable file, documented retention schedule and deletion confirmation. No mandatory indefinite archiving. |
| DAT-02 R | Account deletion, consent withdrawal, export and correction; remove or de-identify applicable personal data including derived records, media and queued jobs, with disclosed backup expiry and lawful retention exceptions. Separate financial records from fitness records. |

**Goal evaluation (R).** Compare selected active-calorie target to eligible same-day activity after configured cutoff, using known data coverage. Prevent duplicate notifications, respect opt-outs and rest days, and suggest gentle activity only where appropriate. Let users change or remove goals; do not promote compensatory workouts or unsafe targets. If health data is unavailable, state that rather than inventing activity.

**Retention interpretation (R/O).** User wants one-year maximum tracking plus export/delete choice. Proposed: keep active fitness views limited to rolling 12 months, prompt before aging out, offer export or deletion, and retain an older archive only if expressly chosen and legally permitted. Exact archive retention, default action if no response, media retention, export format, timezone boundary and backup deletion timelines remain O. Do not apply fitness retention to financial records without legal review.

## 08 / Additional scope and technical direction

**Proposed additions — require explicit approval (R).** Each would become part of the full launch only if approved; otherwise excluded from committed scope.

| Module | Proposed capability |
|---|---|
| QR attendance | Time-bound gym check-in, duplicate prevention and attendance history |
| Trainer / staff | Delegated roles, availability, booking, authorised member sharing and chat |
| Class booking | Capacity, schedule, cancellation, waitlist and attendance |
| Health integrations | HealthKit / Health Connect, steps and activity sync, supported wearable data |
| Body / water tracking | Optional measurements, progress photos, hydration and reminders |
| Nutrition expansion | Macros, regional meal plans, barcode and voice input, dietary preferences |
| Engagement | Streaks, rewards, referrals, non-coercive milestones, AI fitness chatbot |
| Gym operations | Branches, equipment maintenance, public ratings/reviews, advanced analytics |
| Admin interfaces | Responsive web portal for gym owners and Super Admin; mobile controls if needed |
| Independent access | Fitness usage without a gym membership; access and premium terms to approve |

**Technical preferences (C).** Java Spring Boot, AI-assisted development, open-source AI, minimise recurring costs, cross-platform mobile, complete approved release before public launch. User volume not specified.

**Recommended implementation (R, not final HLD).** Flutter/Dart shared mobile UI; Spring Boot modular monolith, PostgreSQL with Flyway, object storage, separate Python/FastAPI model worker, persistent background job queue, push via FCM/APNs, and React/TypeScript if web admin is approved. Use Docker Compose for local development; defer Kubernetes and separate microservices until justified. Keycloak or managed/embedded identity, cache, provider and deployment selections remain O.

**AI hosting (R).** Hybrid: on-device lightweight processing where tested and practical, self-hosted inference for larger models. Use local development on available hardware, benchmark representative devices and production CPU/GPU before choosing. Queue inference, compress uploads, cap video length and concurrency, enforce fair quotas, monitor cost per scan and degrade to manual logging. Open-source weights do not mean free hosted inference. No free production hosting or latency guarantee is made.

**Data boundaries (R).** Core records: user, role, gym/tenant, gym application, membership plan/version, offer, invite, order, payment event, settlement/refund, media asset, exercise, questionnaire, workout plan/version, meal/food item, activity observation, goal, notification, consent, export/deletion job and audit event. Personal fitness belongs to user; commercial records tenant-scoped. Exact schema/API design belongs to HLD/LLD.

## 09 / Non-functional requirements and release gates

Proposed engineering targets are starting points for approval, not measured guarantees. Capacity test profile must be set once target scale is known.

| Area | Proposed requirement / verification |
|---|---|
| Security | TLS, encrypted sensitive storage, no card data in app backend, secrets management, MFA for privileged roles, RBAC and tenant isolation; test broken-object access and media URL leakage. |
| Privacy | Explicit purpose notices, minimal data, granular health permissions, private-by-default, auditable sharing, export/deletion; no health data to advertising SDKs or analytics payloads. |
| Reliability | Durable payment/job state, idempotency, retry with backoff, dead-letter/recovery mechanism, reconciliation; restore from backup tested. Proposed availability 99.5% monthly (O approval). |
| Performance | Proposed p95 ordinary API latency under 500 ms at agreed workload, excluding uploads/inference; AI jobs have explicit status, timeout and fallback. AI thresholds and device matrix O. |
| Accessibility | Target WCAG 2.2 AA where applicable; test screen readers, contrast, large text, reduced motion, keyboard web navigation and both themes. |
| Observability | Correlation IDs, structured redacted logs, metrics/alerts for payments, jobs, errors, sync and storage costs; no raw health data or secrets in logs. |
| Recovery | Proposed RPO 24 h/RTO 4 h subject to business approval; payment reconciliation prevents loss of entitlements after restore. |
| Quality | Unit, integration, contract, mobile E2E, security, AI validation, accessibility, restore and app-store sandbox testing. No unresolved critical/high security issues at launch. |

**Compliance readiness (R).** Confirm launch jurisdiction and applicable privacy, consumer, tax, payments, advertising and health-platform requirements. If India is selected, review DPDP Act/Rules and phased commencement with legal counsel [S4]. Adults-only access at launch requires appropriate age gate and process for suspected minors. Health claims and exercise safety need expert review. Complete store privacy disclosures, health permissions declarations, billing checks, account deletion mechanisms and content rights review. No compliance certification is claimed.

**Release gate.** All C and approved R IDs pass acceptance on supported Android/iOS devices; verified gym onboarding and tenant-isolation tests; sandbox and authorised live commerce reconciliation; food estimation benchmarks approved; fitness expert review; privacy/export/deletion tests; accessibility checks; store review and operational runbooks; approved infrastructure budget and support ownership. No public release with unresolved launch-blocking decisions.

**Success measures (R/O).** Track verified gym activation, successful checkout rate, confirmed meal logging rate, plan generation success, repeat usage, support/refund rate, model error and cost per scan. No health-data ad analytics. Define target values, telemetry consent and aggregation after pilot baseline; no invented commercial targets.

## 10 / Decision register and implementation sequence

The following choices remain open; suggested defaults are proposals only. Product owner is the approval owner; legal/finance, fitness and security specialists review applicable items.

| ID | Outstanding choice | Recommendation / dependency |
|---|---|---|
| D01 | Brand and market | Formivaro working name; verify trademark/domain/store; confirm India-first or other market. |
| D02 | Admin surface, login, roles | Web admin + mobile customer app; email/social sign-in, privileged MFA; staff/trainer and non-member scope approval. |
| D03 | Gym business rules | Confirm branches, KYC evidence, invite semantics, reviews, same-gym overlap, plan renewal/pause/refunds and moderation. |
| D04 | Settlement and commercial terms | Marketplace split if commission approved; gateway eligibility, KYC, tax, commission, refund ownership and settlement timing. |
| D05 | Premium AI and ads | Free basic features + scan allowance; paid defined allowance, ad-free. Approve quotas, prices, ad placements and networks. |
| D06 | Fitness data access | User-private by default; optional consent-scoped trainer access only if approved. |
| D07 | Activity and nutrition | Approve manual/health sync, nutrient and exercise data sources, macro/diet features, goal rules and reminder cadence. |
| D08 | AI and infrastructure | Benchmark commercial-use open-source models; choose device/server split, hosting, max monthly spend, upload limits and traffic profile. |
| D09 | Retention and age gate | Rolling year, opt-in archive, export/delete; approve older-data defaults, media/backups, financial retention and adult verification. |
| D10 | Additional modules | Approve or exclude each module in section 08, including admin web and independent users. |
| D11 | Quality and release | Approve supported OS/device matrix, numeric SLOs, AI thresholds, content library scope, support ownership and launch jurisdiction. |

**Delivery sequence (R).** 1) Scope approval and brand check; 2) UX journeys, design system and architecture/ADR; 3) repo, CI, identity and tenancy; 4) gym discovery/content and commerce; 5) food inference/nutrition; 6) workout and activity/notifications; 7) privacy, ads, premium and approved extensions; 8) integrated testing, closed pilot and store submission. All approved modules ship together. A closed test is not a public MVP.

**Change control.** Store PRD in Git, assign stable IDs, use ADRs for technical choices and record approval/date for changes. AI coding agents must implement only approved requirements, add tests by ID, protect secrets/health data and flag ambiguous business rules rather than inventing defaults. No production credentials or deployment are part of this PRD.

## 11 / Reference material and approval

Official references checked 6 December 2026. Revalidate before implementation and store submission, because policy and regulatory requirements may change.

[S1] Apple App Review Guidelines — payments, subscriptions, privacy, health data and app review. https://developer.apple.com/app-store/review/guidelines/

[S2] Google Play Payments policy — distinction between physical services (including gym memberships) and digital app features, with applicable exceptions. https://support.google.com/googleplay/android-developer/answer/9858738?hl=en

[S3] Google Play health permissions guidance — restrictions on advertising use of health and fitness data. https://support.google.com/googleplay/android-developer/answer/12991134?hl=en

[S4] MeitY Digital Personal Data Protection Rules 2025 and enforcement timeline — review applicable obligations and commencement if India launches first. https://www.meity.gov.in/documents/act-and-policies/digital-personal-data-protection-rules-2025-gDOxUjMtQWa

[S5] Razorpay Route — candidate provider for marketplace split settlements; eligibility and terms not confirmed. https://razorpay.com/route/

[S6] IP India trademark search — conduct exact and phonetic search for relevant classes and jurisdictions. https://ipindia.gov.in/trade-marks-before-you-apply-search-existing-trademarks

**Approval checklist**
- [ ] Confirm baseline scope and approve or reject proposed modules.
- [ ] Approve D01–D11 or assign owners and explicit launch dependencies.
- [ ] Approve commercial model, privacy policy approach, model benchmark plan and budget.
- [ ] Approve acceptance criteria, quality targets and release gate.
- [ ] Record approval in the repository; proceed to HLD/LLD and UI/UX.

**Product owner:** Pending approval.  **Technical design approval:** Pending.  **Legal / payment / content review:** Pending.

**Document limitations:** This is a consolidated requirements baseline, not a signed specification, implemented app, legal opinion, trademark clearance, model accuracy report or cost estimate. It contains explicit recommendations because the user requested standards and open-choice guidance. No unconfirmed questionnaire response is assumed. No code has been created or deployed. Brand and technology names are candidates only.
