# Troubleshooting, Permissions, Offline Mode, and FAQ

## Location Permission, GPS Settings, and Indoor Accuracy
Location access is essential for live campus navigation, GPS route recording, and on-site Location Capture. Campus Navigator handles every permission state like a real production app:
1. **Location Permission Denied**: The app explains why location access is required and provides a button to re-prompt the permission dialog or open your phone's **App Settings** (`Location -> Allow While Using the App`).
2. **Location Services (GPS) Turned Off**: If device GPS is disabled, the app displays a clear message with a 1-tap button to open your phone's **Location Settings** directly.
3. **Approximate / Reduced Accuracy or Weak Indoor Signal**: For on-site Location Capture, stand outdoors near the building doorway and wait for the **Green (`<= 15 m`)** accuracy meter. If your phone is set to Approximate Location, tap **Request Precise Location**. For student navigation indoors, you can always select a manual **Starting point** or toggle **Simulation Mode**.

## Offline Cache, Blank Map Tiles, and Pending Sync Outbox
1. **Offline Browsing**: Campus Navigator caches your profile, **Sections**, **Locations**, and **Routes** locally using `shared_preferences`. If you open the app in airplane mode or poor reception, cached data loads immediately with an offline banner.
2. **Offline Location Capture Outbox**: When an Admin captures a new Location outdoors without internet connectivity, the capture is queued in the local **Pending sync** outbox with a client-generated UUID and uploads automatically when the network returns.
3. **Blank Map Tiles**: OpenStreetMap tiles require internet on first view; if tiles fail to load offline, the route polyline, markers, and turn-by-turn text steps continue to work without crashing.

## Troubleshooting Google Maps Links and Frequently Asked Questions
- **Why does my Google Maps link say "This link only has a place name, not coordinates"?**
  Some links (`?cid=...`, `/place/Name` without `@lat,lng` or `!3d..!4d..`, or `g.co/kgs/...`) do not contain numeric coordinates. In Google Maps, **long-press the exact spot on the map**, copy the coordinates shown, and paste them into **Capture Location**, or use **Pick on map**.
- **Can an Admin from one university edit another university's locations?**
  No. Row-Level Security (`is_university_admin(university_id)`) strictly isolates every university's Sections, Locations, Routes, and Support Threads at the PostgreSQL level.
