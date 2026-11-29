# Admin Capture Location Guide

## On-Site GPS Capture and Accuracy Tips
Admins can physically walk to any campus building, classroom, lab, or facility and capture its exact coordinates using the **Capture Location** screen (`My location` tab). For the highest GPS accuracy:
1. Stand **outdoors at the building entrance or doorway** with a clear view of the sky. Indoor roofs and concrete walls degrade satellite signals.
2. Watch the live accuracy meter: **Green (`<= 15 m`)** is ideal, **Amber (`15–50 m`)** is acceptable, and **Red (`> 50 m`)** indicates weak reception.
3. Tap **Capture here** to collect GPS fixes over a 10-second averaging window (or until 8 high-accuracy samples arrive). The app drops stale fixes older than 10 seconds, filters out spatial outliers using Median Absolute Deviation (MAD), and computes an inverse-variance (`1 / accuracy^2`) weighted coordinate.
4. Captures taken via live GPS with accuracy `<= 15 m` earn the **On-site verified** badge on Location Details.

## Adding a Location from a Google Maps Link
Admins can import coordinates directly from a shared map link on the **Paste link** tab:
1. Copy any link or message containing a map URL and tap **Paste from clipboard**, then tap **Resolve**.
2. **Supported links**:
   - Short Google Maps share links (`https://maps.app.goo.gl/...` and `https://goo.gl/maps/...`) — resolved safely over HTTPS (up to 5 hops).
   - Full Google Maps place links containing `!3d<lat>!4d<lng>` pin data (preferred over the `@lat,lng` map viewport center) or `?q=lat,lng`, `?ll=lat,lng`, and `?destination=lat,lng`.
   - Apple Maps (`maps.apple.com/?ll=`), OpenStreetMap (`#map=zoom/lat/lng` or `?mlat=&mlon=`), and Waze (`waze.com/ul?ll=`).
3. **Links that do NOT contain coordinates**: Place-name-only links (`?cid=...`, `/place/Name` without `@` or `!3d`, or `g.co/kgs/...`) do not embed latitude/longitude. In Google Maps, **long-press the exact spot on the map**, copy the numeric coordinates shown at the top/bottom, and paste them into Campus Navigator, or use **Pick on map**.

## Supported Coordinate Formats and Plus Codes
On the **Coordinates** tab (or in the link field), admins can paste:
1. **Decimal degrees**: `33.6844, 73.0479`, `(33.6844 73.0479)`, or semicolon/newline separated.
2. **Hemisphere notation**: `33.6844 N, 73.0479 E` or `33.6844N 73.0479E`.
3. **Degrees, Minutes, Seconds (DMS & DM)**: `33°41'03.8"N 73°02'52.4"E` or `33°41.06'N 73°02.87'E`.
4. **Geo URIs**: `geo:33.6844,73.0479`.
5. **Plus Codes (Open Location Codes)**: Full codes (`8J5RM2MX+X5`) and short codes (`M2MX+X5 Islamabad`, automatically recovered relative to your university's campus center).
6. If latitude and longitude appear reversed (e.g., `73.0479, 33.6844`), the parser automatically swaps them into valid order and shows an amber warning chip.

## Duplicate Detection, Distance Warnings, and Re-Capture
Before saving, Campus Navigator runs automatic sanity checks:
1. **Nearby Duplicate Check (`<= 15 m`)**: If an existing Location is within 15 meters (e.g., *"Lecture Hall A-101 is 6 m away"*), the app offers **Update existing** (`updateExisting`) to refresh only its coordinates/accuracy/source, or **Save as new anyway**.
2. **Same-Section Name Check**: Duplicate names inside the same Section (case-insensitive) are blocked so students never see ambiguous rooms.
3. **Far-from-Campus Warning (`> 3 km`)**: If a coordinate is more than 3 km from your university's campus center, an explicit confirmation is required before saving.

## Walk-to-Add Mode and Offline Pending Sync Outbox
1. **Walk-to-Add Mode**: Start at an origin landmark (such as Main Campus Gate), tap **Start walking**, walk along the pathway to the destination entrance, and tap **Arrive & Save**. The app records your walking waypoints every 5 meters, averages the destination GPS fix, creates the Location, and saves the Route in one step.
2. **Offline Outbox (Pending Sync)**: If you capture a location outdoors where cellular or Wi-Fi signal drops, the capture is stored in the local **Pending sync** outbox with a client-generated UUID and syncs automatically (idempotently) as soon as connectivity returns.
