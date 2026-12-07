# Phase 1A — Backend authentication, FMV-001–003 (partial)

Adds a bearer-only Spring resource server with issuer, signature, expiry and audience validation, a versioned identity migration, explicit idempotent provisioning, and a self profile read. No realm roles grant platform or gym privileges. No user self-registration, adult eligibility verification, role assignments, RLS, mobile login, admin BFF or production authentication configuration yet. All other API routes remain denied. UTC/en are initial editable-in-future defaults; no health access until approved adult gate. Local development only; HTTP and the loopback CLI client are not production settings. The new POST provisioning route is an explicit addition to the draft LLD rather than writing from GET.

## Existing Keycloak instance (do not delete the volume)

1. In the Keycloak console at http://localhost:8081 select the **formivaro** realm (not master).
2. Open Clients → Import client. Import `infrastructure/keycloak/formivaro-local-cli.json`. If already present, verify it rather than creating another. Standard flow on, client authentication off, implicit flow and direct access grants off, PKCE S256, valid redirect exactly `http://127.0.0.1:8765/callback`. Under Client scopes → dedicated scope → Mappers, verify audience mapper adds custom audience `formivaro-api` to access token only. If import unavailable, create the client with these settings manually. Startup realm import skips existing realms; no reset required.
3. Users → Add user, choose a fresh local test username, first/last name, email if required by realm, save. Credentials → Set password, temporary off for this disposable test user. Do not assign administrative roles. Do not commit password. Registration stays disabled until age and enrollment flow is implemented.
4. Fresh Keycloak volumes automatically get the test client from realm.json; still create a test user manually.

## Verify

Start existing postgres/keycloak containers. Stop/restart Spring Boot with `bash scripts/start-backend.sh`. V2 is additive; never edit V1 or run `flyway clean`.

```
curl -i http://localhost:8080/api/v1/status
curl -i http://localhost:8080/api/v1/me
python3 scripts/auth-smoke.py
```

Use the local test user in the browser, not the Keycloak master admin. Expect 401 for anonymous profile, version 0.2.0 in status, and PASS for provisioning. Token stays in memory. The script uses a fixed local callback port 8765; stop any conflicting process or free the port. Do not share credentials or tokens.

Java tests: `cd services/backend-spring-boot && mvn test` under Java 21 with Docker running. Testcontainers tests apply V1 then V2 and check concurrency, isolation and blocked accounts. MockMvc tests check route rules, not cryptographic validation; real Keycloak smoke test covers actual token validation for positive and malformed-token cases. Wrong audience/issuer, expiry, production RLS, MFA and full end-to-end coverage remain follow-up gates. No Maven/Docker execution was possible in the artifact authoring environment.

For non-local environments configure issuer and trusted JWKS URI explicitly, HTTPS, no loopback test client and a separate admin cookie BFF with CSRF protection. Do not expose these dev services publicly.
