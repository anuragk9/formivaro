-- FORMIVARO LLD v1.0: partial PostgreSQL schema for design review only.
-- Not a Flyway migration. Execute only in a disposable DB with an owner role.
-- Runtime roles/grants, tenant policies, provider/worker policies, privacy cascades,
-- full table inventory and production security tests are intentionally pending.
BEGIN;
CREATE SCHEMA identity;
CREATE SCHEMA tenancy;
CREATE SCHEMA marketplace;
CREATE SCHEMA commerce;
CREATE SCHEMA membership;
CREATE SCHEMA nutrition;
CREATE SCHEMA ai;
CREATE SCHEMA infra;

CREATE TABLE identity.user_account (
 id uuid PRIMARY KEY, status text NOT NULL CHECK(status IN ('ACTIVE','LOCKED','DELETING','DELETED')),
 adult_verified_at timestamptz, time_zone text NOT NULL, locale text NOT NULL,
 created_at timestamptz NOT NULL DEFAULT now(), version bigint NOT NULL DEFAULT 0
);
CREATE TABLE identity.identity_subject (
 id uuid PRIMARY KEY, user_id uuid NOT NULL REFERENCES identity.user_account(id),
 issuer text NOT NULL, subject text NOT NULL, UNIQUE(issuer,subject)
);
CREATE TABLE tenancy.gym (
 id uuid PRIMARY KEY, owner_id uuid NOT NULL REFERENCES identity.user_account(id),
 name text NOT NULL, slug text NOT NULL UNIQUE,
 status text NOT NULL CHECK(status IN ('PENDING','APPROVED','REJECTED','SUSPENDED')),
 country char(2) NOT NULL, created_at timestamptz NOT NULL DEFAULT now(), version bigint NOT NULL DEFAULT 0
);
CREATE TABLE tenancy.role_assignment (
 id uuid PRIMARY KEY, gym_id uuid NOT NULL REFERENCES tenancy.gym(id),
 user_id uuid NOT NULL REFERENCES identity.user_account(id), role text NOT NULL,
 state text NOT NULL CHECK(state IN ('ACTIVE','REVOKED')), expires_at timestamptz,
 granted_by uuid NOT NULL REFERENCES identity.user_account(id), UNIQUE(gym_id,user_id,role)
);
CREATE INDEX role_assignment_user_idx ON tenancy.role_assignment(user_id,state);
CREATE TABLE marketplace.plan (
 id uuid PRIMARY KEY, gym_id uuid NOT NULL REFERENCES tenancy.gym(id), title text NOT NULL,
 status text NOT NULL CHECK(status IN ('DRAFT','PUBLISHED','RETIRED')), version bigint NOT NULL DEFAULT 0,
 UNIQUE(gym_id,id)
);
CREATE TABLE marketplace.plan_version (
 id uuid PRIMARY KEY, gym_id uuid NOT NULL, plan_id uuid NOT NULL,
 revision integer NOT NULL CHECK(revision>0), amount_minor bigint NOT NULL CHECK(amount_minor>=0),
 currency char(3) NOT NULL, duration_unit text NOT NULL CHECK(duration_unit IN ('DAY','MONTH')),
 duration_count integer NOT NULL CHECK(duration_count>0), terms text NOT NULL,
 effective_from timestamptz NOT NULL, UNIQUE(gym_id,id), UNIQUE(gym_id,plan_id,revision),
 FOREIGN KEY(gym_id,plan_id) REFERENCES marketplace.plan(gym_id,id)
);
CREATE TABLE commerce.quote (
 id uuid PRIMARY KEY, gym_id uuid NOT NULL, user_id uuid NOT NULL REFERENCES identity.user_account(id),
 plan_version_id uuid NOT NULL, base_minor bigint NOT NULL CHECK(base_minor>=0),
 discount_minor bigint NOT NULL CHECK(discount_minor>=0 AND discount_minor<=base_minor),
 tax_minor bigint NOT NULL CHECK(tax_minor>=0), total_minor bigint NOT NULL CHECK(total_minor>=0),
 currency char(3) NOT NULL, expires_at timestamptz NOT NULL, snapshot jsonb NOT NULL,
 created_at timestamptz NOT NULL DEFAULT now(),
 CHECK(total_minor=base_minor-discount_minor+tax_minor),
 FOREIGN KEY(gym_id,plan_version_id) REFERENCES marketplace.plan_version(gym_id,id),
 UNIQUE(gym_id,user_id,id)
);
CREATE TABLE commerce.purchase_order (
 id uuid PRIMARY KEY, gym_id uuid NOT NULL, user_id uuid NOT NULL, quote_id uuid NOT NULL UNIQUE,
 state text NOT NULL CHECK(state IN ('CREATED','PENDING','PAID','FAILED','CANCELLED')),
 total_minor bigint NOT NULL CHECK(total_minor>=0), currency char(3) NOT NULL,
 snapshot jsonb NOT NULL, paid_at timestamptz, created_at timestamptz NOT NULL DEFAULT now(),
 version bigint NOT NULL DEFAULT 0, UNIQUE(gym_id,id), UNIQUE(gym_id,user_id,id),
 FOREIGN KEY(gym_id,user_id,quote_id) REFERENCES commerce.quote(gym_id,user_id,id),
 CHECK((state='PAID')=(paid_at IS NOT NULL))
);
CREATE INDEX order_user_date_idx ON commerce.purchase_order(user_id,created_at DESC);
CREATE TABLE commerce.payment_attempt (
 id uuid PRIMARY KEY, gym_id uuid NOT NULL, order_id uuid NOT NULL,
 provider text NOT NULL, merchant_account text NOT NULL, provider_order_id text, provider_payment_id text,
 reference text NOT NULL UNIQUE, state text NOT NULL CHECK(state IN ('INITIATED','AUTHORIZED','CAPTURED','FAILED')),
 amount_minor bigint NOT NULL CHECK(amount_minor>=0), currency char(3) NOT NULL,
 FOREIGN KEY(gym_id,order_id) REFERENCES commerce.purchase_order(gym_id,id),
 UNIQUE(provider,merchant_account,provider_order_id), UNIQUE(provider,merchant_account,provider_payment_id)
);
CREATE TABLE commerce.provider_event (
 id uuid PRIMARY KEY, provider text NOT NULL, merchant_account text NOT NULL,
 external_event_id text NOT NULL, payload_digest text NOT NULL, encrypted_payload_ref text,
 state text NOT NULL CHECK(state IN ('RECEIVED','PROCESSING','PROCESSED','FAILED')),
 received_at timestamptz NOT NULL DEFAULT now(), UNIQUE(provider,merchant_account,external_event_id)
);
CREATE INDEX provider_event_queue_idx ON commerce.provider_event(state,received_at);
CREATE TABLE membership.membership (
 id uuid PRIMARY KEY, gym_id uuid NOT NULL, user_id uuid NOT NULL, source_order_id uuid NOT NULL UNIQUE,
 plan_version_id uuid NOT NULL, status text NOT NULL CHECK(status IN ('ACTIVE','EXPIRED','CANCELLED','REVOKED')),
 starts_at timestamptz NOT NULL, ends_at timestamptz NOT NULL CHECK(ends_at>starts_at),
 snapshot jsonb NOT NULL, version bigint NOT NULL DEFAULT 0,
 FOREIGN KEY(gym_id,user_id,source_order_id) REFERENCES commerce.purchase_order(gym_id,user_id,id),
 FOREIGN KEY(gym_id,plan_version_id) REFERENCES marketplace.plan_version(gym_id,id)
);
CREATE INDEX member_user_idx ON membership.membership(user_id,status,ends_at);
CREATE INDEX member_gym_idx ON membership.membership(gym_id,status,ends_at);
CREATE TABLE nutrition.food (
 id uuid PRIMARY KEY, canonical_name text NOT NULL, source text NOT NULL, source_food_id text,
 UNIQUE(source,source_food_id)
);
CREATE TABLE nutrition.nutrient_version (
 id uuid PRIMARY KEY, food_id uuid NOT NULL REFERENCES nutrition.food(id), revision integer NOT NULL CHECK(revision>0),
 kcal_100g numeric(12,3) NOT NULL CHECK(kcal_100g>=0), protein_g numeric(12,3) NOT NULL CHECK(protein_g>=0),
 carbs_g numeric(12,3) NOT NULL CHECK(carbs_g>=0), fat_g numeric(12,3) NOT NULL CHECK(fat_g>=0),
 provenance jsonb NOT NULL, UNIQUE(food_id,revision)
);
CREATE TABLE ai.inference_job (
 id uuid PRIMARY KEY, user_id uuid NOT NULL REFERENCES identity.user_account(id), task text NOT NULL,
 state text NOT NULL CHECK(state IN ('QUEUED','RUNNING','REVIEW_REQUIRED','SUCCEEDED','FAILED','CANCELLED')),
 input_ref uuid NOT NULL, model_version text NOT NULL, attempt integer NOT NULL DEFAULT 0 CHECK(attempt>=0),
 max_attempts integer NOT NULL CHECK(max_attempts>0), available_at timestamptz NOT NULL DEFAULT now(),
 lease_until timestamptz, lease_token uuid, result_ref uuid, error_code text,
 UNIQUE(user_id,id), CHECK(attempt<=max_attempts),
 CHECK(state<>'RUNNING' OR (lease_until IS NOT NULL AND lease_token IS NOT NULL))
);
CREATE INDEX ai_due_idx ON ai.inference_job(available_at,id) WHERE state='QUEUED';
CREATE INDEX ai_lease_idx ON ai.inference_job(lease_until) WHERE state='RUNNING';
CREATE TABLE nutrition.food_scan (
 id uuid PRIMARY KEY, user_id uuid NOT NULL, asset_id uuid NOT NULL, job_id uuid NOT NULL UNIQUE,
 state text NOT NULL CHECK(state IN ('QUEUED','RUNNING','REVIEW_REQUIRED','CONFIRMED','FAILED','CANCELLED')),
 result_version integer NOT NULL DEFAULT 0 CHECK(result_version>=0), created_at timestamptz NOT NULL DEFAULT now(),
 UNIQUE(user_id,id), FOREIGN KEY(user_id,job_id) REFERENCES ai.inference_job(user_id,id)
);
CREATE TABLE nutrition.meal (
 id uuid PRIMARY KEY, user_id uuid NOT NULL REFERENCES identity.user_account(id), client_mutation_id uuid NOT NULL,
 scan_id uuid UNIQUE, eaten_at timestamptz NOT NULL, local_date date NOT NULL, time_zone text NOT NULL,
 meal_type text NOT NULL, total_kcal numeric(12,3) NOT NULL CHECK(total_kcal>=0),
 protein_g numeric(12,3) NOT NULL CHECK(protein_g>=0), carbs_g numeric(12,3) NOT NULL CHECK(carbs_g>=0),
 fat_g numeric(12,3) NOT NULL CHECK(fat_g>=0), version bigint NOT NULL DEFAULT 0,
 UNIQUE(user_id,id), UNIQUE(user_id,client_mutation_id),
 FOREIGN KEY(user_id,scan_id) REFERENCES nutrition.food_scan(user_id,id)
);
CREATE INDEX meal_user_date_idx ON nutrition.meal(user_id,local_date);
CREATE TABLE nutrition.meal_item (
 id uuid PRIMARY KEY, user_id uuid NOT NULL, meal_id uuid NOT NULL,
 nutrient_version_id uuid REFERENCES nutrition.nutrient_version(id), label_snapshot text NOT NULL,
 grams numeric(12,3) NOT NULL CHECK(grams>0), kcal numeric(12,3) NOT NULL CHECK(kcal>=0),
 protein_g numeric(12,3) NOT NULL CHECK(protein_g>=0), carbs_g numeric(12,3) NOT NULL CHECK(carbs_g>=0),
 fat_g numeric(12,3) NOT NULL CHECK(fat_g>=0), provenance jsonb NOT NULL,
 FOREIGN KEY(user_id,meal_id) REFERENCES nutrition.meal(user_id,id) ON DELETE CASCADE
);
CREATE INDEX meal_item_owner_idx ON nutrition.meal_item(user_id,meal_id);
CREATE TABLE infra.outbox (
 event_id uuid PRIMARY KEY, event_type text NOT NULL, schema_version integer NOT NULL CHECK(schema_version>0),
 aggregate_id uuid NOT NULL, tenant_id uuid, payload jsonb NOT NULL,
 occurred_at timestamptz NOT NULL DEFAULT now(), published_at timestamptz
);
CREATE INDEX outbox_pending_idx ON infra.outbox(occurred_at) WHERE published_at IS NULL;
CREATE TABLE infra.inbox (
 consumer text NOT NULL, event_id uuid NOT NULL, processed_at timestamptz NOT NULL DEFAULT now(),
 PRIMARY KEY(consumer,event_id)
);
CREATE TABLE infra.idempotency (
 principal_id uuid NOT NULL, operation text NOT NULL, key text NOT NULL, request_digest text NOT NULL,
 state text NOT NULL CHECK(state IN ('PENDING','COMPLETED','FAILED')), response_ref uuid, expires_at timestamptz NOT NULL,
 PRIMARY KEY(principal_id,operation,key)
);
-- Example owner-only policies. Fail closed without a valid transaction-local context.
-- Do not grant unrestricted write access or add a permissive worker bypass.
ALTER TABLE nutrition.meal ENABLE ROW LEVEL SECURITY;
ALTER TABLE nutrition.meal FORCE ROW LEVEL SECURITY;
CREATE POLICY meal_owner ON nutrition.meal
 USING (user_id = nullif(current_setting('app.user_id',true),'')::uuid)
 WITH CHECK (user_id = nullif(current_setting('app.user_id',true),'')::uuid);
ALTER TABLE nutrition.meal_item ENABLE ROW LEVEL SECURITY;
ALTER TABLE nutrition.meal_item FORCE ROW LEVEL SECURITY;
CREATE POLICY meal_item_owner ON nutrition.meal_item
 USING (user_id = nullif(current_setting('app.user_id',true),'')::uuid)
 WITH CHECK (user_id = nullif(current_setting('app.user_id',true),'')::uuid);
ALTER TABLE nutrition.food_scan ENABLE ROW LEVEL SECURITY;
ALTER TABLE nutrition.food_scan FORCE ROW LEVEL SECURITY;
CREATE POLICY scan_owner ON nutrition.food_scan
 USING (user_id = nullif(current_setting('app.user_id',true),'')::uuid)
 WITH CHECK (user_id = nullif(current_setting('app.user_id',true),'')::uuid);
-- Other private/tenant tables must receive reviewed policies before any runtime grants.
COMMIT;
-- Transaction example (application sets context from validated identity, not request body):
-- BEGIN; SELECT set_config('app.user_id', :verified_user_uuid, true); ... COMMIT;
-- Queue claim pattern (privileged worker role and policies to be designed):
-- SELECT id FROM ai.inference_job WHERE state='QUEUED' AND available_at<=now()
--   AND attempt<max_attempts ORDER BY available_at,id LIMIT 1 FOR UPDATE SKIP LOCKED;
-- UPDATE selected row with lease_token, lease_until, attempt=attempt+1, state='RUNNING'; COMMIT;
-- Complete only if state='RUNNING' AND lease_token=:token AND lease_until>now(),
--   and owner is not deleting/deleted; owning-module state update + outbox atomic.
