# UniBus Test & Verification Report (`TEST_REPORT.md`)

## 1. Static Analysis & Security Verification
- **`flutter analyze`**: `0` errors, `0` warnings (`No issues found!`).
- **`dart run tool/security_check.dart`**: `31 / 31` checks passed (RLS on all 22 tables, `driver_credentials_valid()` hash snapshot verification, `admin-manage-driver` org isolation, `current_student_bus_id()` single-bus isolation, position validation trigger, 7-day student bus change cooldown, SSRF protection, and secret scan).
- **`dart run tool/ingest_kb.dart --dry-run`**: `17` UniBus RAG knowledge base chunks verified across 6 markdown documents.
- **`dart run tool/simulate_trip.dart --load-test-50`**: `1,000` concurrent 50-bus fleet ETA updates completed in `80 ms` (`80.3 µs` average per-bus ETA snapshot latency, well under the `1 ms` budget).

## 2. Automated Unit, Widget & Responsive Overflow Test Suite (`flutter test`)
- **`test/validators_and_eta_test.dart` (9 tests)**:
  - E.164 phone normalizer (`03001234567`, `3001234567`, `+923001234567`, `00923001234567`, formatted strings, country allowlist).
  - Bus number normalizer (`12`, `7B`, `BUS12`, `A`), number plate normalizer (`ICT-4821`), and driver login ID + synthetic email (`tariq.bus12@drivers.unibus.invalid`).
  - `UniBusEtaEngine`: inbound stop sequence reversal, monotonic live stop ETAs with intermediate dwell accumulation, stale (`> 90s`) and signal lost (`> 300s`) classification, and "Missed the Bus?" Catch-Up verdicts (`Walk` vs `Ride`).
- **`test/unibus_e2e_test.dart` (3 tests)**:
  - Student onboarding with join code verification, strict single-bus isolation, 7-day bus change cooldown, and admin override.
  - Admin bus creation, driver login creation, trip start, delay report, and trip completion notifications.
  - 3-way Sign-In (`Student | Driver | Admin`) and `DriverShellScreen` verification (confirming zero driver password-change UI).
- **`test/auth_provisioning_test.dart` (9 tests)**:
  - Welcome screen with animated University Bus + hovering GPS pin, 19-point University Registration Requirements Checklist, User Agreement & Terms, forced initial admin password change, brute-force lockout, and responsive overflow matrix (`320x568`, `360x640`, `412x915`, `768x1024` at `1.0x` and `1.3x` text scale).
- **`test/location_capture_test.dart` & `test/navigation_engine_test.dart` & `test/widget_test.dart` (76+ tests)**:
  - 45+ Google Maps URL / coordinate / DMS / Plus Code parser cases, inverse-variance GPS fix averaging, and polyline geometry utilities.
