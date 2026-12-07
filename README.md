# Formivaro — Phase 0 foundation

Local-only starter. No real member data, AI inference, payment, authentication flows, media storage or tenant business features yet. No cloud accounts required. PRD/HLD/LLD and review-only SQL/OpenAPI are included unchanged. Do not apply review SQL to the database. The only active Flyway migration is V1 foundation. All non-status backend routes are denied; Keycloak is provisioned, not wired into backend or clients yet.

## Requirements
macOS Apple Silicon, Java 21, Maven, Docker Compose (running), Flutter, Xcode, Node 22.12+ (or compatible), Python 3.11+, Git, openssl. If Java 21 is missing: `brew install --cask temurin@21`. Do not change Android Studio's bundled JDK. Use Maven 3.6.3+.

## Run locally
From repository root, run `bash scripts/init-local.sh` and `docker compose up -d postgres`. Check `docker compose ps`. Start Keycloak separately with `docker compose up -d keycloak` when Docker has sufficient memory. Dev-only realm and administrator; password in local `.env` (do not share). Keycloak console: http://localhost:8081. The identity container uses a local persistent development store, not the production topology. Database and Keycloak ports are loopback-only.

Terminal 1 (repo root): `bash scripts/start-backend.sh`. Check http://127.0.0.1:8080/api/v1/status. The endpoint performs a real database query.

Terminal 2 (repo root): `cd services/ai-service-python && python3 -m venv .venv && source .venv/bin/activate && python -m pip install -r requirements.txt && python -m uvicorn app.main:app --host 127.0.0.1 --port 8000`. Inference is explicitly NOT_CONFIGURED.

Terminal 3 (repo root): `cd apps/admin-web && npm install && npm run dev`. Open http://localhost:5173, click Check connection. Vite proxies API requests; no permissive CORS required.

Terminal 4 (repo root): `bash scripts/bootstrap-mobile.sh`, then `cd apps/mobile-flutter`. Generate native projects locally with installed Flutter (not shipped). Boot an iOS simulator using `xcrun simctl boot <UUID>` if needed. Run `flutter run -d <UUID> --dart-define=API_BASE_URL=http://127.0.0.1:8080`. Click Check connection. If iOS blocks plain HTTP, diagnose ATS locally; do not disable ATS in release builds. The standard Android emulator maps `10.0.2.2` to the host loopback interface. Keep the backend bound to loopback. If connectivity fails, diagnose emulator networking before changing the bind address. Run `flutter run -d <android-id> --dart-define=API_BASE_URL=http://10.0.2.2:8080`. Never expose real data with dev configuration.

## Verify
`bash scripts/smoke-test.sh` from root after all three services are running. Backend: `cd services/backend-spring-boot && mvn test` (Java 21). AI: activate venv and `python -m pytest -q`. Admin: `npm run build` after npm install. Mobile: `flutter analyze && flutter test` after bootstrap. Commit generated platform projects and dependency lockfiles after first successful local build. Dependency pins/ranges are initial selections, not an audited production lockfile. CI starter workflow excludes mobile until native files are generated, and excludes end-to-end infrastructure tests until Phase 1.

## Stop
Ctrl+C in native service terminals, then `docker compose down` from root. Volumes persist; do not run `down -v` unless intentionally deleting local data.

## Next milestone
Phase 1: Keycloak OIDC authorization code + PKCE, resource server JWT issuer/audience validation, user provisioning, gym registration/verification, tenant-scoped role assignments, PostgreSQL RLS and integration tests. No domain endpoint may be exposed before authorisation tests pass. Pricing, provider terms, AI benchmarks and licensing remain release gates.

## Phase 1A authentication

See [authentication setup and verification](docs/development/phase1-authentication.md). This is a backend-only first slice, not the complete production login flow.
