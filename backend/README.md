# Melodian Backend (Render deploy)

Node + Express + Prisma + Postgres. Supabase provides the managed Postgres
database; everything else (auth, business logic, atomic QR consumption,
Paystack verification) runs in this service.

Implements the design in the project's build plan document:

- **Single restaurant only** — `src/routes/restaurant.js` enforces a
  `count() === 1` invariant; the schema doesn't carry a restaurant selector
  in the Flutter UI.
- **6 tables** matching build plan §3 (`users`, `restaurants`, `menu_items`,
  `orders`, `order_items`, `qr_tokens`).
- **Role-based auth** — signup screen allows only `customer` and
  `dispatch_agent`; admin is created by `prisma/seed.js` and forced to change
  password on first login.
- **Atomic QR consumption** — see `src/utils/tokens.js` + `src/routes/qr.js`
  (when added in Phase 4). Token validation, signature check, and the
  `UPDATE ... WHERE used = false ... RETURNING` are a single Postgres
  transaction; no SELECT-then-UPDATE gap.
- **NGN throughout** — the schema has no `currency` column; all monetary
  fields are `numeric(10, 2)` and the Flutter app uses `₦`.

## Local setup

```bash
cd backend
cp .env.example .env       # fill in DATABASE_URL, JWT secrets, QR_TOKEN_SECRET
npm install
npx prisma migrate dev     # creates the schema in your local Postgres
npm run seed               # prints the admin password ONCE to stdout
npm run dev                # nodemon-equivalent (node --watch)
```

## Deploy to Render

The repo root contains `render.yaml`. Render will pick it up and provision:

- A free Postgres instance (`melodian-db`).
- A free web service (`melodian-backend`) that builds with
  `npm install && npx prisma generate && npx prisma migrate deploy && npm run seed`
  and starts with `npm start`.

Secrets (`JWT_ACCESS_SECRET`, `JWT_REFRESH_SECRET`, `QR_TOKEN_SECRET`) are
auto-generated. You'll need to set `PAYSTACK_SECRET_KEY` and
`PAYSTACK_PUBLIC_KEY` manually via the Render dashboard before going live.

## API surface (Phase 1)

| Method | Path                    | Auth          | Notes                                            |
| ------ | ----------------------- | ------------- | ------------------------------------------------ |
| GET    | `/health`               | none          | Liveness probe                                   |
| POST   | `/api/auth/register`    | none          | Customer or dispatch_agent only                  |
| POST   | `/api/auth/login`       | none          | Returns `{user, accessToken, refreshToken}`      |
| POST   | `/api/auth/refresh`     | none          | Refresh-token rotation                           |
| POST   | `/api/auth/change-password` | Bearer    | Clears `must_change_password` on success         |
| POST   | `/api/auth/logout`      | Bearer        | Revokes all refresh tokens for the user          |
| GET    | `/api/auth/me`          | Bearer        | Current user                                     |
| GET    | `/api/restaurant`       | Bearer        | The single restaurant row                        |
| POST   | `/api/restaurant/menu-qr/regenerate` | Bearer (admin) | New menu-discovery QR token           |

Phase 2–5 will add `/api/menu`, `/api/orders`, `/api/admin/*`,
`/api/dispatch/*`, `/api/qr/consume`, and `/api/payments/*`.