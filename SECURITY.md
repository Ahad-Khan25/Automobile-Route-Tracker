# UniBus Security & Threat Model (`SECURITY.md`)

## 1. Admin-Only Driver Credential Control (`driver_credentials_valid()`)
- Drivers sign in with `<login_id>` (mapped to synthetic non-routable `<login_id>@drivers.unibus.invalid`) and an admin-assigned password created via the `admin-manage-driver` Edge Function.
- Because Supabase Auth permits any authenticated user to call `supabase.auth.updateUser({ password })`, UniBus enforces admin-only credential control in PostgreSQL:
  - Whenever an admin creates a driver or resets a driver's password, `admin-manage-driver` calls `public.sync_driver_credential_snapshot(p_driver_id)`, storing `auth.users.encrypted_password` in `public.drivers.credential_hash_snapshot`.
  - Every driver RLS policy and RPC calls `public.driver_credentials_valid()`, which verifies `u.encrypted_password = d.credential_hash_snapshot`.
  - If a driver changes their own password outside admin control, `driver_credentials_valid()` immediately returns `false`, locking the driver out of all trip and position actions and surfacing a `"Locked: credentials changed outside admin"` badge to the admin.

## 2. Support-Provisioned University Admins
- Self-registration exists for **Students only**. There is no admin sign-up in the app.
- University focal persons submit a request via `"Want to register your university? Contact our support team"` (`request-admin-access` Edge Function with 4 KB payload cap, honeypot, SHA-256 IP rate limiting, and generic response).
- Support staff provision verified admins via `dart run tool/provision_admin.dart --org <slug>`, requiring a forced password change (`must_change_password = true`, `complete_password_change()`) on first login.

## 3. Server-Side Bus Position Validation & Private Realtime Broadcast
- `public.validate_and_broadcast_bus_position()` rejects out-of-range coordinates, implausible speeds (`> 45 m/s`), future timestamps (`> 2 min`), out-of-order pings, `< 1 s` rate-limit violations, and teleports (`implied speed > 150 m/s`), then broadcasts minimal payloads to private Realtime channels `bus:<bus_id>` and `org:<org_id>:fleet`.
