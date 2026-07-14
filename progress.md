# Progress log

This file is the record of what actually happened, not just the plan. See
the build plan document for the full design.

## Phase 1 — Foundation
Status: in progress

### Backend (Node + Express on Render, Supabase as managed Postgres)

- [x] `backend/package.json` — deps: express, prisma, bcryptjs, jsonwebtoken, zod, helmet, cors, morgan, dotenv
- [x] `backend/.env.example` — DATABASE_URL, JWT_*, QR_TOKEN_SECRET, PAYSTACK_* (test keys per build plan)
- [x] `backend/render.yaml` — provisions `melodian-backend` (free web) + `melodian-db` (free Postgres)
- [x] `backend/prisma/schema.prisma` — mirrors build plan §3 exactly (6 tables: User, Restaurant, MenuItem, Order, OrderItem, QrToken + RefreshToken for JWT rotation). Single-restaurant invariant enforced in code, not just schema. NGN throughout (no `currency` column per §3).
- [x] `backend/src/server.js` + `app.js` — Express entry + middleware stack (helmet, cors, morgan, json, error handler)
- [x] `backend/src/middleware/auth.js` — `requireAuth` (Bearer JWT verify) + `requireRole(...)` (RBAC guard)
- [x] `backend/src/routes/auth.js` — POST /api/auth/register (Customer/Dispatch Agent only — admin never signed up), login, refresh, change-password, logout, me
- [x] `backend/src/routes/restaurant.js` — GET /api/restaurant (single row, enforces `count() === 1`); POST /api/restaurant/menu-qr/regenerate (admin only)
- [x] `backend/src/utils/tokens.js` — `generateSignedToken()` (HMAC-SHA256 over 32 random bytes), `verifySignedToken()` (constant-time compare), `generateMenuQrToken()` for the static menu-discovery QR
- [x] `backend/src/utils/passwords.js` — bcrypt hash + 18-char random password generator for the admin seed
- [x] `backend/src/utils/refreshTokens.js` — random opaque refresh token + SHA-256 hash + expiry parser
- [x] `backend/prisma/seed.js` — creates one admin (`admin@restaurant.local` by default, `must_change_password=true`) and the single restaurant row; **prints the generated password once to stdout** per §4; idempotent on re-run
- [x] `backend/README.md` — local setup + Render deploy instructions + Phase 1 API table
- [ ] Atomic QR consume endpoint (`POST /api/qr/consume`) — schema/Prisma ready, route pending (Phase 4)
- [ ] Menu CRUD routes (`GET/POST/PATCH/DELETE /api/menu` and `/api/admin/menu`) — Phase 2
- [ ] Order placement + status state machine — Phases 2 + 4
- [ ] Paystack initialize + verify (server-side only per §2 item 1) — Phase 3
- [ ] Dispatch agent + admin order endpoints — Phase 4/5

### Flutter app (HTTP client → Render backend)

- [x] `lib/models/*` rewritten to match the build plan §3 schema (`AppUser`, `Restaurant`, `MenuItem`, `Order`, `OrderItem` is now embedded in `Order` since §3 has no separate enum for line status, `QrToken` with `purpose` enum)
- [x] `lib/models/user_role.dart` — exactly three values: `customer`, `dispatch_agent`, `admin`. `signUpSelectable` exposes only the first two per §4
- [x] `lib/config/api_config.dart` — `API_BASE_URL` via `--dart-define`
- [x] `lib/services/api_client.dart` — Bearer-token-aware HTTP client; throws typed `ApiFailure` on non-2xx
- [x] `lib/services/secure_token_storage_service.dart` — `readAccessToken()` added so the API client can attach the Bearer
- [x] `lib/core/errors/api_failure.dart` + updated `auth_failure.dart` — typed errors
- [x] `lib/repositories/contracts.dart` — abstract `AuthRepository`, `RestaurantRepository`, `MenuRepository`, `OrderRepository`, `QrTokenRepository`; `OrderInput`, `OrderLineInput`, `ConsumeQrTokenResult`
- [x] `lib/repositories/http_auth_repository.dart` — talks to backend; calls `/api/auth/*`
- [x] `lib/repositories/http_restaurant_repository.dart` — talks to backend; single-restaurant invariant
- [x] `lib/providers/auth_provider.dart` — extended with `changePassword(...)` and `mustChangePassword` getter (used by router)
- [x] `lib/providers/restaurant_provider.dart` — app-state holder for the single restaurant row
- [x] `lib/screens/auth/login_screen.dart` — unchanged from before
- [x] `lib/screens/auth/register_screen.dart` — full name + email + phone + password, role selector limited to `UserRole.signUpSelectable` (Customer / Dispatch Agent) per §4
- [x] `lib/screens/auth/change_password_screen.dart` — forced-password-change flow (unreachable unless `must_change_password=true`)
- [x] `lib/screens/auth/splash_screen.dart`, `customer/customer_home_screen.dart`, `delivery/dispatch_agent_home_screen.dart`, `admin/admin_dashboard_screen.dart` — placeholder homes, one per role
- [x] `lib/routes/app_router.dart` — go_router with role guards. Catches deep-link attempts to wrong-role routes (customer can't navigate to /admin or /dispatch even by URL); force-redirects to `/change-password` whenever `must_change_password=true`
- [x] `lib/main.dart` — `MultiProvider` (Auth + Restaurant), `MaterialApp.router(routerConfig:)`, throws a clear error if `API_BASE_URL` is missing
- [x] `pubspec.yaml` — `supabase_flutter`, `firebase_core`, `firebase_messaging`, `jwt_decoder` removed; `http: ^1.2.2` and `qr_flutter: ^4.1.0` added (no client ever talks to Supabase directly — all data flows through the Render backend)
- [x] `test/widget_test.dart` — updated to stub `AuthRepository` from the new contract
- [x] `flutter analyze` clean, release APK builds (63.2 MB)

### Notes / decisions made

- **Final architecture.** Node + Express on Render, Supabase Postgres as the database (via `DATABASE_URL`). No Supabase client in the Flutter app — all data flows through the backend. This matches what the user clarified mid-session after the build plan was pasted.
- **Earlier detours acknowledged.** The very first attempt on this project was a Node/Express/Prisma backend that got scrapped. The build plan was then read as "Supabase only" and I pivoted the wrong way — apologies to the user; corrected after clarification. The Supabase-direct path was removed (`supabase/` directory deleted, `supabase_flutter` removed from pubspec) and the Node backend was rebuilt.
- **Single-restaurant enforcement.** `backend/src/routes/restaurant.js` throws on `count() === 0` or `count() > 1` — keeps the §0 invariant honest instead of silently picking a row.
- **Currency.** Schema has no `currency` column. All `Decimal(10,2)` fields are interpreted as NGN throughout. The Flutter UI uses `₦`. (When Paystack wiring lands in Phase 3, transactions will be initialized in NGN.)
- **Atomic QR consumption.** Will live in `src/routes/qr.js` (Phase 4) using a Prisma `$transaction` that runs `updateMany({ where: { token, used: false, expiresAt: { gt: now() } }, data: { used: true, usedAt: now() } })` and inspects `count()` — same single-statement semantics as the build plan's recommended Postgres pattern. Will also disambiguate expired vs. already-used vs. tampered via distinct error codes per §4 (so the UI can show distinct messages).
- **Admin is never signed up.** `POST /api/auth/register` accepts only `customer` and `dispatch_agent` per §4. Admin is created by `prisma/seed.js` and forced to change password on first login (`must_change_password = true` → router sends them to `/change-password`).
- **JWTs, not Supabase Auth.** Backend signs its own access + refresh tokens. Refresh tokens are rotated on use (old token revoked, new pair issued) and stored hashed (SHA-256) in `refresh_tokens` — so a stolen token hash is useless to the server. `POST /api/auth/logout` revokes all active refresh tokens for the user.

### Blockers / not-yet-verified live

- No `DATABASE_URL` is configured in this environment, so `npm run seed` and `npm run dev` cannot be exercised here. What's verifiable: `flutter analyze` is clean, the release APK builds (63.2 MB), the Prisma schema parses, and the route handlers are wired end-to-end against the Prisma client. The Phase 1 DoD half that requires "all three roles log in and land on distinct screens" needs a real Render Postgres + running the seed.
- Atomic QR consume endpoint and Paystack verification are explicitly deferred to Phase 4 / Phase 3 per the build plan.

### Last updated
2026-07-14 — end of Phase 1 scaffold. Ready to start Phase 2 (menu CRUD + customer cart) when you give the go-ahead.