# Admin Guide: Live Fleet Map, Buses, Driver Credential Control, Stops & Join Codes

## Live Fleet Map
- The **Admin Fleet Map** displays every bus belonging to your university (`org_id`), labeled with its bus number (`BUS 12`, `BUS 7B`, `BUS 3A`) and status color:
  - **Green**: On trip & on time
  - **Amber**: Reported delay
  - **Red**: Signal lost (`> 5 min` without GPS heartbeat)
  - **Indigo/Grey**: Not started / idle
- Use the status filter chips (`All`, `On trip`, `Delayed`, `Not started`, `Signal lost`) or tap any bus chip/marker to focus on a single bus and inspect its route polyline and next-stop ETA.

## Adding Buses & Assigning Drivers
- Tap **+ Add Bus** on the Admin Fleet card.
- **Bus Number**: `1..10` uppercase letters or digits (`12`, `7B`, `A1`, `BUS12`). Must be unique within your university.
- **Number Plate**: Normalized uppercase (`ICT-4821`, `RIK-9034`). Must be unique within your university.
- **Capacity & Driver**: Set seating capacity (`1..200`) and optionally assign an active driver from your university.

## Admin-Only Driver Credential Control (`admin-manage-driver`)
- Tap **+ Driver Login** to create a driver account:
  - Enter the driver's Full Name, Login ID (`4..30` lowercase characters, e.g. `rashid.bus15`), and Contact Phone (normalized to E.164 `+923...`).
  - Leave the password blank to auto-generate a strong CSPRNG password, or type a custom strong password.
  - A **one-time credential dialog** appears with **Copy** and **Share via WhatsApp** buttons.
- **Database Credential Lock (`driver_credentials_valid()`)**:
  - Every time an admin sets or resets a driver's password, the Edge Function snapshots `auth.users.encrypted_password` into `drivers.credential_hash_snapshot`.
  - If a driver ever modifies their own password outside admin control, `driver_credentials_valid()` evaluates to `false`, locking the driver out of all RLS writes and RPCs and showing a **"LOCKED: credentials changed outside admin"** badge in the Admin Drivers list until the admin taps **Reset Pwd**.

## Managing Route Stops, Schedules & Student Roster
- **Adding Stops**: Admins can add stops by tapping on the map, pasting a Google Maps link or coordinates, or capturing on-site GPS. Each stop has an ordered sequence (`seq`), scheduled minutes from outbound start (`offset_min`), dwell time (`dwell_sec`, default `45s`), and terminal flag.
- **Join Code Rotation**: Tap the **Join Code** chip on the Admin Fleet header to rotate your university's student onboarding code at any time.
- **Student Bus Override**: While students can only self-change their bus once every 7 days, admins can reassign any student's bus immediately from the **Student Roster** tab.
