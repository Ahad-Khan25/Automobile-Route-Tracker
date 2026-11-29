# Codebase Reuse & Adaptation Map — Campus Navigator -> UniBus

This document audits every module copied from **Campus Navigator** (`@045add2`) and records what is **Kept**, **Adapted**, or **Removed** for **UniBus** (University Bus Tracker).

---

## 1. KEEP & ADAPT

| Layer / Path | Original Responsibility | UniBus Adaptation |
|---|---|---|
| `lib/ui/theme/campus_theme.dart` | Material 3 Light & Dark theme, unified typography, wavy center-hump `FloatingPillNavBar`, `TabletNavigationRail`, status pills, confirm dialogs | **Kept & Extended**: Preserves the user's preferred visual theme, wavy bottom navigation bar, and responsive layout system; adds bus status badges (`On time`, `Delayed`, `Not started`, `Signal lost`) and Catch-Up verdict chips (`Can make it`, `Tight`, `Can't make it`). |
| `lib/ui/intro/intro_screen.dart` & `lib/ui/intro/widgets/pastel_wave_backdrop.dart` | Launch splash animation & static GPU-friendly wave backdrop | **Kept & Rebranded**: Rebranded to **UniBus** (`kAppName`); replaces `CampusExplorerIllustration` (walking student) with `BusExplorerIllustration` (**animated University Bus with floating GPS location pin & radar rings above it**). |
| `lib/ui/auth/**` | Welcome, Sign-In, Sign-Up, Register Your University (19-point checklist, User Agreement, `raastasupport2026@gmail.com`), Forced Password Change, Admin TOTP MFA | **Adapted**: Welcome screen displays the new animated **University Bus with floating location pin**; Sign-In uses a 3-way segmented control (`Student | Driver | Admin`) with `"Keep me signed in"` toggle (default ON); Sign-Up / Phone OTP + 4-step Onboarding Wizard (`Name -> University & Join Code -> Bus -> Boarding Stop`) is exclusively for **Students**; **Register your university** flow is preserved for focal person admin onboarding. |
| `tool/provision_admin.dart`, `revoke_admin.dart`, `reset_admin_password.dart`, `list_admins.dart`, `_support_env.dart` | Out-of-band support CLI for admin provisioning | **Adapted**: Adds `--org` (`slug`, `name`, `city`, `join_code`) support so the support CLI creates/assigns organizations and scopes provisioned admins to `profiles.org_id`. |
| `supabase/functions/request-admin-access/index.ts` | Public rate-limited Edge Function for university registration requests | **Kept**: Validates fields, enforces honeypot + 4 KB cap + SHA-256 IP rate limiting (3/h) + email rate limiting (1/24h). |
| `supabase/functions/ask-navigator/index.ts` & `tool/ingest_kb.dart` | RAG assistant Edge Function + Markdown knowledge base chunker | **Adapted**: Re-pointed to UniBus knowledge base (`knowledge/01-unibus-overview-and-roles.md` .. `04-admin-fleet-and-credentials.md`) covering bus tracking, student phone OTP, driver trips, ETA calculation, and the Missed-Bus Catch-Up Helper. |
| `lib/core/geo_utils.dart`, `lib/core/location_parser.dart`, `lib/core/location_access.dart` | Haversine distance, bearing, polyline projection, 10s weighted GPS fix averaging, Google/Apple/OSM/Waze link & Plus Code parser, OS permission helper | **Kept & Extended**: Reused directly for **Admin Route & Stop Editor** (adding stops via map tap, pasted Google Maps links/short links, coordinates/Plus Codes, or on-site GPS capture) and extended by `lib/core/eta/eta_engine.dart` and `lib/core/validators.dart`. |
| `lib/data/local_cache.dart` | `SharedPreferences` offline cache | **Adapted**: Caches organization, bus route/stops, schedules, `"Keep me signed in"` preference, active driver trip state (for crash/restart recovery), and offline buffered driver GPS pings. |

---

## 2. REMOVED (Cleanly Deleted)

| Removed Path | Reason for Removal |
|---|---|
| `supabase/migrations/002_location_capture.sql`, `003_admin_provisioning.sql` | Replaced by a clean, from-scratch multi-university bus tracking schema (`supabase/schema.sql` & `supabase/migrations/001_unibus_schema.sql`). |
| `knowledge/01-overview-and-auth.md`, `02-admin-management-and-routes.md`, `03-user-browsing-and-navigation.md`, `04-troubleshooting-and-faq.md`, `admin-capture-location.md` | Campus room/lecture-hall knowledge base replaced by UniBus knowledge base docs. |
| Legacy campus room/section browse & walking turn-by-turn UI | Replaced by **Student Bus Map + Stop ETA Timeline + Missed-Bus Catch-Up Helper**, **Driver Trip & Live GPS Broadcast Console**, and **Admin Live Fleet Map + Bus/Driver/Route/Schedule/Student Management**. |

---

## 3. NEW MODULES ADDED FOR UNIBUS

1. `lib/core/validators.dart`: Pure, unit-tested E.164 phone normalizer (`03XXXXXXXXX`, `3XXXXXXXXX`, `+923XXXXXXXXX`, `00923...` -> `+923XXXXXXXXX`), country code allowlist validator, bus number normalizer (`^[A-Za-z0-9]{1,10}$` -> uppercase), number plate normalizer (`^[A-Z0-9][A-Z0-9 -]{2,14}$`), and driver `login_id` validator (`^[a-z0-9][a-z0-9._-]{3,29}$`).
2. `lib/core/eta/eta_engine.dart` & `lib/core/eta/routing_provider.dart`: Pure-Dart direction-aware ETA engine (polyline snap with hysteresis, monotonic progress, off-route fallback `straight_line * 1.3`, EMA speed smoothing `alpha = 0.3` clamped to `[4, 20]` m/s, per-stop dwell time accumulation, staleness/signal-lost detection, scheduled timetable preview, and Missed-Bus Catch-Up Helper slack & verdict calculator).
3. `lib/ui/intro/widgets/bus_explorer_illustration.dart`: Custom 60/120 FPS vector animation of a **University Bus with a floating GPS location pin and radar rings hovering over it** on the Welcome screen.
4. `supabase/functions/admin-manage-driver/index.ts`, `route-geometry/index.ts`, `push-notify/index.ts`: Edge Functions for admin-only driver credential lifecycle, cached route geometry, and FCM push notifications.
5. `tool/simulate_trip.dart`: CLI trip simulator & load-test harness that replays routes with configurable speed, GPS jitter, stop dwell pauses, and dropout buffering.
