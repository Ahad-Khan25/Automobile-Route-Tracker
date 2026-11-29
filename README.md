# Campus Navigator — Multi-University Role-Based Campus Map & RAG Assistant

One Flutter (Material 3) mobile application with **Role-Based Access (`admin` & `user`)**, **Secure Out-of-Band Admin Provisioning** (no self-signup admins), and **Multi-University Tenant Isolation** (`university_id`), built with **Supabase** (Auth, PostgreSQL + `pgvector` + `pg_trgm`, Row-Level Security, Realtime, Edge Functions) and **flutter_map** (OpenStreetMap).

---

## 1. Auth Entry Flow & Secure Admin Provisioning (`003_admin_provisioning.sql`)

### Business Rule
- **Students & Visitors (`User`)**: Anyone can tap **Create account** or **Continue with Google** on the Welcome screen. Public sign-up can **only ever** produce `role = 'user'`. The Sign-Up screen displays a read-only `Account type: User` chip and has zero role selector.
- **University Focal Persons (`Admin`)**: Admins can **never** self-register.
  1. On the **Welcome** screen, tap **"Want to register your university? Contact our support team"** (`lib/ui/auth/register_university_screen.dart`).
  2. Review the **19-Point Registration Requirements Checklist** (University #1–5, Focal Person #6–9, Authorization #10–12, Mandatory User Agreements #13–15, and After-Approval Onboarding #16–19) and the **University Admin User Agreement & Terms**.
  3. Tap **"Send a request"**, complete the request form, accept Agreements #13, #14, and #15, and email the signed **Authorization Letter on university letterhead** (#10) to our support team at **`raastasupport2026@gmail.com`**.
  4. After out-of-band verification (see [`docs/ADMIN_ONBOARDING.md`](file:///C:/Users/khana/OneDrive/Desktop/Tek-Knights-VisioMAD-Project/docs/ADMIN_ONBOARDING.md)), support provisions the account via CLI (`tool/provision_admin.dart`) with a 20-character CSPRNG temporary password (`must_change_password = true`, 72-hour expiry) delivered across separate channels.
  5. At first login on the **Admin** tab, the focal person is forced to set a new password (`ForcedPasswordChangeScreen` -> RPC `complete_password_change()`) before any Admin screen or DB write (`public.is_admin()`) is unlocked.

---

## 2. Google OAuth & Mobile App Credentials

Use these exact values when creating your Google Cloud OAuth Client IDs and configuring Supabase Google Auth:

| Setting | Value |
|---|---|
| **Android Package Name (`applicationId`)** | `io.supabase.campusnav` |
| **Android Debug SHA-1 Certificate Fingerprint** | `05:3D:CC:58:7D:DF:C4:03:9B:66:57:F4:9B:A2:EE:D0:E7:C8:48:91` |
| **Android Debug SHA-256 Certificate Fingerprint** | `33:17:5A:87:A8:C2:8E:C4:F1:F1:27:77:CB:97:7C:7C:10:C3:60:30:C0:2B:22:48:8A:DD:8B:B0:EE:DC:A4:BF` |
| **iOS Bundle Identifier (`PRODUCT_BUNDLE_IDENTIFIER`)** | `io.supabase.campusnav` |
| **App Deep-Link Redirect URI (Android & iOS)** | `io.supabase.campusnav://login-callback/` |
| **Supabase OAuth Callback URL (Web Client Redirect URI)** | `https://fkbdrrojdglxvpzqxuid.supabase.co/auth/v1/callback` |
| **Official Support & Verification Email** | `raastasupport2026@gmail.com` |

---

## 3. Database Setup (`supabase/schema.sql`, `002_location_capture.sql`, `003_admin_provisioning.sql`, `supabase/seed.sql`)

1. Open the **Supabase SQL Editor** for project `fkbdrrojdglxvpzqxuid`.
2. Run [`supabase/schema.sql`](file:///C:/Users/khana/OneDrive/Desktop/Tek-Knights-VisioMAD-Project/supabase/schema.sql) (includes `002_location_capture.sql` and `003_admin_provisioning.sql`: drops `admin_allowlist`, locks down `profiles` columns, defines `public.is_admin()`, `public.complete_password_change()`, `admin_access_requests`, `admin_provisioning_log`, and restrictive MFA policies).
3. If upgrading an existing database, run [`supabase/migrations/003_admin_provisioning.sql`](file:///C:/Users/khana/OneDrive/Desktop/Tek-Knights-VisioMAD-Project/supabase/migrations/003_admin_provisioning.sql).
4. Run [`supabase/seed.sql`](file:///C:/Users/khana/OneDrive/Desktop/Tek-Knights-VisioMAD-Project/supabase/seed.sql) (seeds universities, 5 sections, 15+ locations, and routes; contains **no** admin accounts).
5. Provision your demo admin via the support CLI (using a gitignored `.env.support` with `SUPABASE_URL` and `SUPABASE_SERVICE_ROLE_KEY`):
   ```powershell
   dart run tool/provision_admin.dart --email <official-email> --name "<Full Name>" --university "FAST-NUCES Islamabad Campus"
   ```

---

## 4. Deploying Edge Functions (`ask-navigator` & `request-admin-access`) & Ingesting Knowledge Base

1. Deploy Edge Functions:
   ```bash
   supabase secrets set GEMINI_API_KEY="your-gemini-api-key"
   supabase functions deploy ask-navigator
   supabase functions deploy request-admin-access
   ```
2. Ingest the Markdown docs in `knowledge/*.md` (`01-overview-and-auth.md`, `02-admin-management-and-routes.md`, `03-user-browsing-and-navigation.md`, `04-troubleshooting-and-faq.md`, `admin-capture-location.md`, `admin-access.md`, `auth-flow.md`) into `kb_chunks`:
   ```powershell
   dart run tool/ingest_kb.dart --dry-run
   # Or with SUPABASE_URL, SUPABASE_SERVICE_ROLE_KEY, and GEMINI_API_KEY set:
   dart run tool/ingest_kb.dart
   ```

---

## 5. Running the App, Security Verification & Tests

```powershell
# Install dependencies
flutter pub get

# Static analysis & security checks
flutter analyze
dart run tool/security_check.dart

# Run all unit & widget tests (LocationParser, GeoUtils, Secure Admin Provisioning & Auth UI Overflow Matrix)
flutter test
```
