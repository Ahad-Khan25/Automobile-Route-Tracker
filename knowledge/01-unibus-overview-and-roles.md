# UniBus Overview, Roles & Multi-University Isolation

## What is UniBus?
**UniBus** is a multi-university bus tracking and real-time stop ETA system built with Flutter (Material 3) and Supabase. Every university operates as an isolated `organization` (`organizations` table) with strict PostgreSQL Row-Level Security (RLS) so that students, drivers, and admins of one university can never read or modify another university's buses, routes, stops, or trips.

## Roles in UniBus
1. **Student (`role = 'student'`)**:
   - Self-registers using **Phone Number + 6-digit OTP** (`signInWithOtp` / `verifyOTP`).
   - Completes the 4-step **Student Onboarding Wizard**: Full Name -> Search University & enter the **University Join Code** -> Choose Bus -> Choose Boarding Stop.
   - Sees **ONLY their own assigned bus** on the live map, along with the Next Stop, live ETA for every stop along the route, driver Call + WhatsApp card, and the **"Missed the Bus?" Catch-Up Helper**.
   - Can change their assigned bus at most once every **7 days** (enforced on the server; admins can override any time).
2. **Driver (`role = 'driver'`)**:
   - Account and credentials (`Login ID + password`) are created and controlled exclusively by the university's Transport Admin via the `admin-manage-driver` Edge Function.
   - Under the hood, uses a synthetic non-routable auth identity `<login_id>@drivers.unibus.invalid` while storing the driver's real contact phone in `drivers.contact_phone`.
   - Drivers have **no change-password UI**. If a driver attempts to call `updateUser` directly to change their password outside admin control, the database function `driver_credentials_valid()` detects the hash mismatch against `drivers.credential_hash_snapshot` and immediately locks the driver out of all trip actions until an admin resets their password.
3. **University Admin (`role = 'admin'`)**:
   - Provisioned by the UniBus support team (`raastasupport2026@gmail.com`) via `tool/provision_admin.dart --org <slug>` after out-of-band verification.
   - Must complete a forced password change on first login (and optional TOTP MFA).
   - Watches all buses of their university live on the **Admin Fleet Map** (with filters: `All`, `On trip`, `Delayed`, `Not started`, `Signal lost`), and manages buses, drivers, route stops, schedules, student roster, and university join code rotation.
