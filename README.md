# UniBus — Multi-University Bus Tracker (`io.supabase.unibus`)

**UniBus** (`kAppName = 'UniBus'`) is a production-quality, portfolio-grade **Multi-University Bus Tracker** built with **Flutter / Dart (Material 3)** and **Supabase** (PostgreSQL + RLS + Edge Functions + Realtime Broadcast + RAG Assistant).

It reuses and adapts the design system, wavy center-hump navigation bar, support-provisioned admin flow, on-site GPS / Google Maps link stop capture, and test infrastructure from **Campus Navigator** (see [`docs/PROVENANCE.md`](docs/PROVENANCE.md) and [`docs/REUSE_MAP.md`](docs/REUSE_MAP.md)).

---

## Core Product & Roles (Multi-University, Organization-Scoped)

1. **University Admin (`role = 'admin'`)**:
   - Provisioned out-of-band by our support team (`raastasupport2026@gmail.com`) via `dart run tool/provision_admin.dart --org <slug>` after multi-step verification.
   - Forced initial password change + optional TOTP MFA on first sign-in.
   - **Live Fleet Map**: Watches all active buses of their university live on the map with bus number badges (`BUS 12`, `BUS 7B`, `BUS 3A`), status filters (`All`, `On trip`, `Delayed`, `Not started`, `Signal lost`), and single-bus focus.
   - Manages **Buses** (alphanumeric `1..10` uppercase + normalized plate), **Drivers** (creates Driver Login ID + CSPRNG/custom password via `admin-manage-driver` Edge Function with one-time Copy & WhatsApp share), **Routes & Ordered Stops** (map tap, Google Maps link/coordinates parser, on-site GPS capture, scheduled offsets & dwell), **Schedules**, **Student Roster** (with 7-day bus change override), and **University Join Code** rotation.
2. **Bus Driver (`role = 'driver'`)**:
   - Signs in via the **Driver** tab using the Admin-assigned **Driver Login ID + Password** (`<login_id>@drivers.unibus.invalid`).
   - Has **NO change-password UI**. Database function `public.driver_credentials_valid()` compares `auth.users.encrypted_password` against `drivers.credential_hash_snapshot` on every driver RLS policy and RPC—if a driver modifies their password outside admin control, they are immediately locked out until an admin resets it.
   - Starts/ends **Outbound (Morning Pick-up)** and **Inbound (Afternoon Drop)** trips, broadcasts adaptive GPS (`4s` moving / `20s` idle + offline outbox), auto-detects stop arrival (`50 m` geofence), reports delays (`Traffic`, `Breakdown`, `Weather`, `Other`), and includes a built-in **Demo GPS Replay** switch.
3. **Student (`role = 'student'`)**:
   - Self-registers with **Phone Number + 6-digit SMS OTP** (`signInWithOtp` / `verifyOTP`, E.164 phone normalizer defaulting to `+92`).
   - Completes the 4-step **Student Onboarding Wizard**: `Full Name -> Search University & Enter Join Code -> Choose Bus -> Choose Boarding Stop`.
   - Sees **ONLY their own assigned bus** on the map with live Next Stop banner, highlighted Boarding Stop ETA, full stop progress timeline, driver Call + WhatsApp card, and the **"Missed the Bus?" Catch-Up Helper** (`Walk 1.3 m/s` vs `Bike/Ride 6.0 m/s`, slack calculation, and `Can make it` / `Tight` / `Can't make it` verdicts).

---

## Quick Start

1. Copy `lib/core/config.example.dart` to `lib/core/config.dart` (gitignored) and set `SUPABASE_URL` and `SUPABASE_ANON_KEY`.
2. Apply the database schema and seed data to your Supabase project:
   - `supabase/schema.sql` (`supabase/migrations/001_unibus_schema.sql`)
   - `supabase/seed.sql` (2 isolated demo universities: `COMSATS University Islamabad, Wah Campus` with join code `CUIWAH2026` and `FAST-NUCES Islamabad Campus` with join code `FASTISB2026`, 4 buses, routes, stops, and schedules).
3. Run tests and analyzer:
   ```bash
   flutter pub get
   flutter analyze
   dart run tool/security_check.dart
   dart run tool/simulate_trip.dart --load-test-50
   flutter test
   ```
4. Build or run the app:
   ```bash
   flutter run
   flutter build apk --release
   ```
