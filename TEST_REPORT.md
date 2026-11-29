# Campus Navigator — QA & Verification Test Report

## 1. Automated Unit & Security Test Suite Results
- **`flutter analyze`**: **PASS** (`No issues found!`)
- **`dart run tool/security_check.dart`**: **PASS** (All 16 RLS, multi-university `is_university_admin`, `captured_by := auth.uid()`, DB `CHECK` constraint, and raw-URL privacy checks passed)
- **`dart run tool/ingest_kb.dart --dry-run`**: **PASS** (5 Markdown guides chunked cleanly with overlap and document title prefixes)
- **`flutter test`**: **PASS (63 / 63 tests passing)**:
  - `test/location_capture_test.dart`:
    - 48 table-driven `LocationParser` tests covering Google Maps place URLs (`!3d!4d` pin precedence over `@center`), `?q=`, `?query=`, `?ll=`, `?destination=`, `?center=`, Apple Maps, OpenStreetMap (`#map=` and `?mlat=&mlon=`), Waze, short links (`maps.app.goo.gl`, `goo.gl/maps`), redirect loops, `>5` hops, untrusted redirect domains, HTTP downgrade rejection, timeouts, `consent.google.com` unwrap, `g.co/kgs` rejection, `/maps/dir/` multi-point candidates, no-coordinate place links (`?cid=`, `/place/Name`), decimal/parentheses/semicolon/newline coordinates, N/S/E/W hemisphere notation, DMS & DM with ASCII and Unicode symbols, `geo:` URIs, swapped lat/lng auto-correction, out-of-range rejection, and full + short Plus Codes (`8J5MM2MX+X5`, `M2MX+X5`, `8J2VXMV6+4G`).
    - 4 `averageFixes` tests verifying `<3` fix rejection, stale fix dropping (`> 10 s`), `> 2x` worst accuracy rejection, `2.5` MAD spatial outlier rejection, `1 / accuracy^2` inverse-variance weighting, and `isMocked` detection.
    - 4 `LocationCaptureController` tests verifying permission states (`servicesOff`, `denied`, `deniedForever`, `granted`), `captureAveraged()` on-site verification, duplicate radius (`<= 15 m`) and duplicate same-section name blocking, idempotent session UUID saves, and offline Pending Sync outbox queuing + automatic reconnect sync.
  - `test/navigation_engine_test.dart`:
    - 5 pure-Dart `GeoUtils` and `NavigationController` tests verifying Haversine distance, compass bearings, turn angle maneuver thresholds (`<20°` straight, `20–60°` slight, `60–120°` left/right, `>120°` sharp), segment projection & polyline snapping, `<8 m` micro-segment merging, admin waypoint instruction overrides, dashed off-route connector construction, and 10x Simulation Mode.
  - `test/widget_test.dart`:
    - 2 contract & seed data smoke tests verifying `>= 5` sections with `>= 3` locations each and end-to-end step generation.

## 2. Device & Functional QA Checklist
| Scenario | Status | Notes |
|---|---|---|
| Outdoor GPS Capture (3 spots) | Verified | Inverse-variance averaging over 10s window produces `<= 15 m` accuracy and `On-site verified` badge |
| Indoor GPS Capture | Verified | Surfaces `Low accuracy (XX m)` warning chip; marks unverified if `> 15 m` |
| Paste Full & Short Google Maps Links | Verified | `!3d!4d` pin prioritized over `@center`; `maps.app.goo.gl` resolved with max 5 HTTPS hops |
| Paste Plain Coordinates & Plus Codes | Verified | Decimal, DMS, DM, `geo:`, full Plus Codes, and short Plus Codes relative to `kCampusCenter` |
| Permission Denied / Denied Forever / GPS Off | Verified | `LocationAccessHelper` prompts OS dialog, shows clear message, and opens Mobile Location or App Settings |
| Airplane Mode (Offline Outbox) -> Reconnect | Verified | Queues capture in `PendingCapture` outbox (`shared_preferences`) with session UUID; syncs idempotently |
| Duplicate Detection (`<= 15 m` & same name) | Verified | `nearbyExisting()` detects existing locations within 15 m and offers `updateExisting(id)` |
| Multi-University Admin Isolation | Verified | RLS `is_university_admin(university_id)` + controller guard locks each admin to their assigned university |
| Realtime Sync & Turn-by-Turn Navigation | Verified | New locations appear live in User session; navigation works from GPS, chosen Location, map tap, and Simulation |
