# Formivaro coding-agent rules (proposed)

Read PRD, HLD and LLD before editing. If they conflict, flag discrepancy rather than inventing business rules. Document deviations as ADRs. Do not use review SQL as an applied migration or treat draft API as frozen.

- Java 21 Spring Boot modular monolith; module internal packages private; verify Spring Modulith dependencies. No cross-module JPA associations; expose DTOs and typed ports.
- Authorise every resource, including gym tenant and private user scope. Validate actual runtime RLS with non-owner roles, and test cross-tenant and cross-user denial. No raw payment/health data in telemetry. No hard-coded secrets.
- Flyway only, immutable applied migrations; clean and upgrade tests. Decimal nutrients, integer money, UTC timestamps, explicit timezone.
- Server determines price and fulfils only verified captured payment; deduplicate provider events and grants. No live payments in automated tests. Use transaction-safe outbox/inbox and retry/fencing for jobs.
- Never save AI estimates without explicit meal confirmation. Use reviewed food/exercise references, licence checks, deterministic rules and safe fallback. No clinical claims or health-data ad targeting.
- Add tests for success, negative access, replay and concurrency. Update contracts, docs and release notes with changes. Use sandbox or mocked dependencies; no paid infrastructure without approval.
- Public launch requires all approved scope and release gates. Unknown rates, quotas, retention defaults, model thresholds and commercial policies remain configuration/decision gates, not arbitrary defaults.
