# Campus Navigator — Architecture & System Design

## 1. High-Level Architecture
Campus Navigator follows a clean 4-layer architecture with strict file ownership boundaries so Backend/Logic, UI (Teammate 1), and Animations (Teammate 2) integrate without merge conflicts:

- **`lib/core/`** (`config.dart`, `constants.dart`, `geo_utils.dart`, `location_parser.dart`, `location_access.dart`):
  - Pure Dart geographic math (`GeoUtils`), GPS fix inverse-variance averaging (`averageFixes`), multi-format coordinate & link parser (`LocationParser`), and OS permission/settings orchestration (`LocationAccessHelper`).
  - **What breaks without it**: Turn-by-turn step generation, polyline snapping, short-link resolution, GPS outlier rejection, and OS permission deep-linking to phone settings would fail.
- **`lib/data/`** (`models.dart`, `local_cache.dart`, `fake_seed.dart`):
  - Immutable domain models (`University`, `AppUser`, `Section`, `Location`, `Waypoint`, `RouteInfo`, `NavStep`, `NavState`, `StartPoint`, `CapturedPoint`, `PendingCapture`, `ChatMessage`, `SupportThread`, `SupportMessage`), `SharedPreferences` persistence (`LocalCache`), and instant offline seed fallback (`FakeSeedData`).
  - **What breaks without it**: Offline startup, JSON serialization with Supabase, and offline Pending Sync outbox persistence would stop working.
- **`lib/state/`** (`controllers.dart`, `location_capture_controller.dart` + individual controller re-exports):
  - 8 `ChangeNotifier` controllers provided at the root in `lib/main.dart`:
    1. `AuthController`: Email/password, Google OAuth (`io.supabase.campusnav://login-callback/`), Visitor mode, profile retry on signup, and **Multi-University selection/locking**.
    2. `SectionsController`: CRUD + Realtime sync + per-section location counts + offline cache.
    3. `LocationsController`: CRUD + synchronous ranked in-memory search + Realtime sync + offline cache.
    4. `RoutesController`: Route lookup/upsert/delete + live GPS track recording (`>= 5 m` filter) + manual waypoint editing.
    5. `NavigationController`: Map path + dashed connector builder, turn-by-turn steps (`<20°` straight, `20–60°` slight, `60–120°` left/right, `>120°` sharp), live GPS stream (`~3 m` filter), `>30 m` off-route recalculation, `<15 m` arrival, and 1-tap `10x` **Simulation Mode**.
    6. `LocationCaptureController`: On-site live GPS capture with 10-second inverse-variance averaging (`1 / accuracy^2`, 2.5 MAD outlier rejection), Google Maps link resolver, decimal/DM/DMS/`geo:`/Plus Code parser, duplicate (`<= 15 m`) and far-from-campus (`> 3 km`) sanity checks, idempotent session UUID saves, offline Pending Sync outbox, Walk-to-Add mode, and CSV bulk import.
    7. `NavigatorChatController`: Optimistic chat bubbles, typing indicator state, Edge Function invocation (`ask-navigator`) with 4-turn history, local knowledge fallback, and 1-tap `escalate()` to Admin Messages.
    8. `SupportController`: Realtime student <-> admin threads & messages, unread badge computation, optimistic send with `failed` retry state, deduplication against Realtime echoes, and `mark_thread_read` RPC.
- **`supabase/`** (`schema.sql`, `seed.sql`, `migrations/002_location_capture.sql`, `functions/ask-navigator/index.ts`):
  - PostgreSQL schema with `pgvector` (768-d embeddings), `pg_trgm` search indexes, triggers (`handle_new_user`, `protect_profile_role_and_university`, `sync_location_university`), and Row-Level Security (`is_university_admin(university_id)`).

## 2. Multi-University Tenant Isolation
Every tenant-scoped table (`profiles`, `sections`, `locations`, `routes`, `support_threads`) carries a `university_id` foreign key referencing `public.universities(id)`.
- **PostgreSQL RLS Enforcement**: Write policies on `sections`, `locations`, `routes`, and admin actions on `support_threads` require `public.is_university_admin(university_id)`, which checks `profiles.role = 'admin' AND profiles.university_id = target_uni_id`.
- **Trigger Protection**: `protect_profile_role_and_university` prevents any admin from changing their assigned `university_id` to interfere with another university.
