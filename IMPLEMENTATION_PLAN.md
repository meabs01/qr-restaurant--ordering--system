# Melodian — Implementation Plan (Locked-in Spec)

This file is the source of truth for what to build. See `progress.md` for the
execution log of what's actually been done.

## Roles (4 total)

| Role | Sign-up | Key fields |
|---|---|---|
| Customer | Self-signup → 6-digit email code (24h, SMTP) | email, name, phone, email_verified, menu_share_token |
| Admin | Auto-created from `.env` (`ADMIN_EMAIL` + `ADMIN_PASSWORD`) on first server boot | email + password |
| Dispatcher | Created by admin (no self-register) | email, name, phone, vehicle_type, base_rate, per_km_rate, avg_delivery_minutes, rating, availability |
| Waiter | Created by admin (no self-register) | email, name, phone, profile_pic, status (`free`/`occupied`) |

## Single restaurant, NGN only, many concurrent orders per customer allowed

## Order flow — one `orders` table with `order_type` enum

- **In-restaurant**: scan table QR (token encodes `{restaurantId, tableLabel}`) → menu → cart → checkout (pick from free waiters, waiter auto-flips to `occupied`) → Paystack → backend issues HMAC-signed **payment QR** customer shows to waiter → waiter scans → status → `payment_confirmed` → kitchen → waiter marks `ready` → serves → `served` → `completed`
- **Remote**: login → menu → cart → checkout (pick dispatcher with rate + ETA + rating) → Paystack → HMAC-signed receipt + downloadable PDF with QR → public tracker (`MLD-XXXX`) → dispatcher delivers → `delivered` → `completed`

## Status state machines (one column, two valid transition sets)

- **in_restaurant**: `placed → payment_confirmed → preparing → ready → served → completed` (+ `cancelled` from `placed` or `payment_confirmed`)
- **remote**: `placed → payment_confirmed → preparing → dispatched → out_for_delivery → delivered` (+ `cancelled` from `placed` or `payment_confirmed`)

## Waiter selection (in-restaurant)

Customer picks from a list of waiters with status=`free`. Selected waiter
auto-flips to `occupied` and is assigned to the order.

## Dispatcher selection (remote)

Backend exposes `GET /api/dispatchers/available` returning each dispatcher's
name, vehicle, base rate, per-km rate, avg ETA, rating. Customer picks one;
that dispatcher is auto-assigned to the order.

## Authentication

- **Email verification** on customer signup: backend generates 6-digit code,
  stores its bcrypt-hashed value with a 24h expiry, sends via SMTP
  (`SMTP_URL` env var). Signup screen asks for the code before login
  completes.
- **Admin** auto-created from `.env` on first server boot if no admin exists.
- **Dispatcher/waiter** cannot self-register. Admin creates them via
  `POST /api/admin/users` with role=`dispatcher` or `waiter`. Admin can
  deactivate and reset passwords.

## Other locked-in choices

- **Stock tracking** on every `menu_item`; atomic decrement on order
  placement; out-of-stock rejected with `out_of_stock` error.
- **Image hosting**: Supabase Storage bucket (`menu-images`).
- **Realtime**: WebSocket per `order_id` (status push).
- **Public tracker**: short code `MLD-XXXX` generated at order creation;
  anyone can `GET /api/track/:code`.
- **Receipt**: HMAC-signed `receipt_token` + downloadable PDF with QR (PDF
  generated client-side via `pdf` + `printing` Flutter packages).
- **Menu share**: each customer has a long-lived `menu_share_token` on
  signup, surfaced on their profile; others can hit
  `GET /api/menu?share=:token` to view the menu without signing up.

## Schema decisions

- **Fold role-specific fields into `User`** (wide) rather than separate
  `dispatcher_profile`/`waiter_profile` tables. Fewer joins, fits a
  single-restaurant app. Dispatcher/waiter-specific fields are nullable
  on `customer`/`admin` rows.
- **`OrderStatusEvents`** — append-only log of every status change with
  `actor_user_id`, `actor_role`, `created_at`. Lets us render a real
  stepper with timestamps instead of just current status.
- **`Tables`** — separate table with `id, restaurant_id, label, qr_token
  unique, created_at`. One row per physical table in the restaurant.

## Build order

1. **Schema overhaul + auth rewrite** — new Prisma schema, email-verification
   signup, auto-create admin from .env, admin endpoints to create
   dispatcher/waiter accounts. Verify with curl.
2. **Menu + tables + customer menu browsing** (in-restaurant scan-to-menu
   works end-to-end) — menu CRUD for admin, table QR generation, customer
   menu browse (with table label auto-attached), cart, in-restaurant
   checkout (with waiter picker).
3. **Paystack + payment confirmation QR + waiter scanner** — Paystack
   init/verify, payment QR generation, waiter's scanner flow. Customer
   can pay, waiter confirms, order progresses to `preparing`.
4. **In-restaurant completion** — kitchen/preparing/ready/served status
   transitions, waiter updates.
5. **Remote flow** — customer login, dispatcher picker, remote checkout,
   public tracker page.
6. **Receipt + downloadable PDF** — HMAC-signed receipt token, client-side
   PDF generation, share via system share sheet.
7. **Dispatcher dashboard + delivery flow** — dispatcher views assigned
   orders, updates status, generates delivery confirmation QR, customer
   scans → `delivered`.
8. **Realtime** — WebSocket order updates.
9. **Admin polish** — analytics, low-stock warnings, user deactivation,
   etc.

## Architecture

- **Backend**: Node + Express + Prisma + Postgres (Supabase as managed
  Postgres via `DATABASE_URL`). Supabase Storage for menu item photos.
- **Mobile**: Flutter (Android + iOS), `go_router`, `provider`, `http`,
  `mobile_scanner`, `qr_flutter`, `pdf` + `printing` for receipts.
- **No Supabase Auth or Supabase client in the mobile app** — all data
  flows through the backend.
