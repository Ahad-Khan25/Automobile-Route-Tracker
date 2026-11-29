# UniBus Architecture (`ARCHITECTURE.md`)

## 1. Multi-Tenant Organization & Role Isolation
Every table in `supabase/schema.sql` (`organizations`, `profiles`, `students`, `drivers`, `buses`, `bus_driver_history`, `routes`, `route_stops`, `schedules`, `trips`, `trip_events`, `bus_positions`, `notifications`, `device_tokens`, `support_threads`, `support_messages`) is scoped by `org_id` with Row-Level Security (RLS) enabled:
- **Admin (`public.is_org_admin(org_id)`)**: Full CRUD within their own university's `org_id`.
- **Driver (`public.is_driver()` + `public.driver_credentials_valid()`)**: Reads own assigned bus, route, stops, and schedules; starts/ends trips and publishes validated position pings for their assigned bus.
- **Student (`public.current_student_bus_id()`)**: Strictly isolated to reading **ONLY their own assigned bus**, its route, stops, schedules, active trip, and live positions.

## 2. Pure-Dart ETA Engine & "Missed the Bus?" Catch-Up Helper (`lib/core/eta/eta_engine.dart`)
- **Direction Ordering**: Orders stops by ascending `seq` for `outbound` (morning pick-up) and reverses `seq` for `inbound` (afternoon drop).
- **Polyline Projection & Hysteresis**: Projects the live bus coordinate onto the route polyline and enforces monotonic progress along the route unless the bus moves `> 100 m` backward.
- **Off-Route Fallback**: When perpendicular distance from the polyline exceeds `100 m`, uses `haversineDistance * 1.3`.
- **EMA Speed Smoothing**: Exponential moving average (`alpha = 0.3`), clamped to `[4.0, 20.0] m/s`, falling back to `8.3 m/s` (`~30 km/h`) when speed `< 1.5 m/s`.
- **Dwell Accumulation**: Adds `dwell_sec` (default `45 s`) for every intermediate stop between the bus and downstream stop `i`.
- **Catch-Up Calculator**: Compares `busEtaSeconds` against `studentTravelSeconds = (haversine * 1.3) / modeSpeedMps` (`Walk = 1.3 m/s`, `Ride = 6.0 m/s`) for every remaining stop and classifies `slack = busEta - studentTravel` into `Can make it (> 2 min)`, `Tight (0..2 min)`, or `Can't make it (< 0)`. Student GPS coordinates never leave the device.
