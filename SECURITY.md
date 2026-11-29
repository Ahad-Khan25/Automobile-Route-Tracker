# Campus Navigator — Security Architecture & Threat Controls

## 1. Admin Provisioning and Role Integrity

### Core Business Rule
University admins are verified institutional focal persons. **Nobody can ever self-register as an admin.** Public sign-up (Email or Google OAuth) can only ever produce `role = 'user'`. A focal person submits a university registration request and emails their signed authorization letter on university letterhead to `raastasupport2026@gmail.com`; our support team verifies the institution out-of-band and provisions credentials using out-of-band CLI tooling (`tool/provision_admin.dart`).

### Source of Truth & Database Authorization (D1–D6)
- **D1 Roles**: `user` (default; the only role self-signup can produce), `admin` (university focal person), `platform_admin` (support staff; DB/CLI only, never in app UI).
- **D2 Server-Only Role Metadata**: The role is written **only** by `service_role` into `auth.users.raw_app_meta_data` (`app_metadata`, which clients cannot modify) and mirrored into `public.profiles.role` by `handle_new_user()` and `sync_auth_app_metadata_to_profile()`. The system **never** reads a role from `raw_user_meta_data` (`user_metadata`), client-writable profile columns, request parameters, or unverified JWT claims.
- **D3 Fresh DB Lookup (`public.is_admin()`)**:
  `public.is_admin()` (`SECURITY DEFINER`, `STABLE`, `set search_path = public`) performs a live lookup on `public.profiles`:
  - `id = auth.uid()`
  - `role = 'admin'`
  - `is_active = true`
  - `must_change_password = false`
  - `not (must_change_password and temp_expires_at < now())` and `(temp_expires_at is null or temp_expires_at > now())`
  - `coalesce(auth.jwt()->'app_metadata'->>'provider', 'email') = 'email'`
  - `public.passes_admin_mfa()` (`aal2` required when `security_settings.require_admin_mfa` is enabled)
- **D4 Self-Signup Always `user`**: `public.admin_allowlist` has been dropped (`003_admin_provisioning.sql`). `handle_new_user()` ignores `raw_user_meta_data` for authorization and assigns `'admin'` only when `raw_app_meta_data->>'role' = 'admin'` on an email-provider user.
- **D5 Defense in Depth**: UI guards + Column-level `REVOKE`/`GRANT` + `BEFORE UPDATE` immutability trigger + RLS policies + `SECURITY DEFINER` RPC checks + Edge Function validation.
- **D6 Email+Password Only for Admins**: Google OAuth sessions are blocked for admins at both the database level (`is_admin()` checks `provider = 'email'`) and client level (`AuthController` immediately signs out).

---

### Threat Closure Matrix (Threats 1–11)

| # | Threat | Control Implemented | Where Enforced | Verification Test |
|---|---|---|---|---|
| **1** | Client sends `role: 'admin'` in `signUp(data: ...)` or calls `updateUser(data: {role: 'admin'})` | `AuthController.signUp` sends only `{'full_name': name}`. `handle_new_user()` completely ignores `raw_user_meta_data` for roles and reads only `raw_app_meta_data->>'role'`. | `lib/state/controllers.dart`, `supabase/migrations/003_admin_provisioning.sql` | `tool/security_check.dart` & `test/auth_provisioning_test.dart` (Tests 1 & 2) |
| **2** | Direct `PATCH` or `INSERT` on `public.profiles` to set `role`, `is_active`, or `must_change_password` | Client `INSERT` policy dropped; `REVOKE INSERT, UPDATE, DELETE ON public.profiles FROM anon, authenticated`; `GRANT UPDATE (full_name, avatar_url, university_id) ON public.profiles TO authenticated`; plus `trg_protect_profile_role` (`BEFORE UPDATE`) raises an exception if any privileged column changes unless caller is `service_role`. | `supabase/migrations/003_admin_provisioning.sql`, `supabase/schema.sql` | `tool/security_check.dart` & `test/auth_provisioning_test.dart` (Test 3) |
| **3** | Pre-hijack: attacker signs up with focal person's email before they activate | No email-based auto-promotion exists (`admin_allowlist` dropped). `tool/provision_admin.dart` refuses to promote an existing self-registered email and alerts the operator to investigate pre-hijack. | `supabase/migrations/003_admin_provisioning.sql`, `tool/provision_admin.dart` | `tool/security_check.dart` & `test/auth_provisioning_test.dart` (Test 5) |
| **4** | Google/OAuth login on an admin email | `handle_new_user()` and `sync_auth_app_metadata_to_profile()` force `role = 'user'` when `provider <> 'email'`. `is_admin()` requires `app_metadata.provider = 'email'`. `AuthController` signs out Google sessions on admin profiles with `"Admins must sign in with email and password."` | `supabase/migrations/003_admin_provisioning.sql`, `lib/state/controllers.dart` | `test/auth_provisioning_test.dart` (Test 6) |
| **5** | RPC or Edge Function accepting a `role` or target `user_id` from client | `complete_password_change()` takes **zero** arguments and operates strictly on `auth.uid()`. `mark_thread_read(p_thread_id)` derives admin status via `is_university_admin()`. `request-admin-access` only inserts into `admin_access_requests` and cannot create users or alter roles. | `supabase/migrations/003_admin_provisioning.sql`, `supabase/functions/request-admin-access/index.ts` | `tool/security_check.dart` & `test/auth_provisioning_test.dart` (Test 4) |
| **6** | Stale JWT keeps working after demotion or revocation | `public.is_admin()` queries `public.profiles` (`role = 'admin' AND is_active = true`) on every request rather than trusting JWT claims. `tool/revoke_admin.dart` sets `is_active = false`, `role = 'user'`, and bans the auth user (`876000h`). | `supabase/migrations/003_admin_provisioning.sql`, `tool/revoke_admin.dart` | `test/auth_provisioning_test.dart` (Test 10) |
| **7** | Brute-forcing or credential stuffing admin logins | Client-side exponential backoff lockout after 5 failed attempts on the Admin tab; generic `"Incorrect email or password."` message prevents enumeration; Supabase Auth server-side rate limits configured (below). | `lib/state/controllers.dart` | `test/auth_provisioning_test.dart` (Brute-force lockout test) |
| **8** | Leaked or never-changed temporary password | Provisioned admins start with `must_change_password = true`, `temp_expires_at = now() + 72h`, and `provisioned_pwd_hash = encrypted_password`. While `must_change_password = true` or expired, `is_admin()` returns `false` (all admin DB writes blocked) and `AppRoot` locks UI to `ForcedPasswordChangeScreen`. `complete_password_change()` verifies `auth.users.encrypted_password <> provisioned_pwd_hash`. | `supabase/migrations/003_admin_provisioning.sql`, `lib/state/controllers.dart`, `lib/ui/app_root.dart` | `test/auth_provisioning_test.dart` (Tests 8 & 9) |
| **9** | Spam/abuse of the access-request form & account enumeration | `request-admin-access` enforces `<= 4 KB` payload cap, strict field lengths, hidden honeypot trap, SHA-256 IP hashing (`3/hour` -> HTTP 429), and per-email limit (`1/24h` -> identical generic 200 message). | `supabase/functions/request-admin-access/index.ts`, `lib/state/controllers.dart` | `test/auth_provisioning_test.dart` (Test 11) |
| **10** | Support tooling leaking `SUPABASE_SERVICE_ROLE_KEY` or credentials into logs/repo | `.env.support` and `.env.*` are gitignored; `tool/_support_env.dart` reads keys from environment only; temporary passwords are generated with `Random.secure()` and printed once to stdout; CI grep check in `tool/security_check.dart` scans the repo. | `.gitignore`, `tool/_support_env.dart`, `tool/security_check.dart` | `tool/security_check.dart` (Test 14) |
| **11** | UI-only guards bypassed by crafted navigation | `RoleSelectorPill` is purely cosmetic + selects the `adminPortal` post-login check. `AppRoot` routes by server profile state (`needsPasswordChange`, `needsMfaEnroll`, `needsMfaVerify`, `signedIn`), and every DB write is gated by `public.is_university_admin(university_id)` in Postgres RLS. | `lib/ui/app_root.dart`, `supabase/schema.sql` | `test/auth_provisioning_test.dart` (Tests 5, 7, 8) |

---

## 2. Recommended Supabase Auth Rate-Limit Settings

Configure the following in **Supabase Dashboard -> Authentication -> Rate Limits**:
- **Sign-in / Token endpoint**: `30 requests / 5 minutes` per IP
- **Password Reset emails**: `3 requests / hour` per email/IP
- **Sign-up endpoint**: `10 requests / hour` per IP
- **MFA Challenge/Verify**: `15 requests / 5 minutes` per IP

---

## 3. Known Demo Trade-Offs & Production Roadmap (P2)

### Demo Trade-Offs
1. **Admin MFA Flag (`security_settings.require_admin_mfa`)**: The database includes restrictive AAL2 policies (`sections_admin_mfa_restrictive`, `locations_admin_mfa_restrictive`, `routes_admin_mfa_restrictive`) and `public.passes_admin_mfa()`. For smooth 2-minute live competition judging without requiring a second physical authenticator phone on stage, `require_admin_mfa` defaults to `false` in the seed row and can be toggled to `true` at any time with:
   ```sql
   update public.security_settings set require_admin_mfa = true where id = 1;
   ```
2. **Email Confirmation Setting**: Provisioned admins are created with `email_confirm: true` by the Admin REST API after out-of-band verification. Student sign-ups respect the project's Supabase Auth confirmation toggle.
3. **No WebAuthn / Hardware Passkeys Yet**: Admins currently use Email + Password + TOTP (`aal2`).

### P2 Production Roadmap
1. **Multi-University Membership Table (`organization_memberships`)**: We already enforce multi-university tenant isolation via `public.universities`, `university_id` on `profiles`, `sections`, `locations`, `routes`, and `support_threads`, and `public.is_university_admin(target_uni_id)`. The next evolution adds a many-to-many `organization_memberships(user_id, university_id, role, is_primary)` table so a consortium focal person can administer multiple satellite campuses.
2. **4-Eyes Cryptographic Approval**: Require two distinct `platform_admin` signatures in `admin_access_requests` before `tool/provision_admin.dart` issues credentials.
3. **WebAuthn / FIDO2 Hardware Keys** and a dedicated **Support Back-Office Portal** protected by corporate SSO + hardware MFA.
