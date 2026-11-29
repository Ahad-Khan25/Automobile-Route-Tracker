# UniBus 5-Minute Live Demo Script (`DEMO_SCRIPT.md`)

## Step 1: Welcome Screen & University Bus Hero Animation (30s)
1. Launch **UniBus**. Point out the animated **University Bus cruising along the route with rolling wheels, LED route header, and the floating GPS Location Pin + radar rings hovering directly above the bus**.
2. Tap **"Want to register your university? Contact our support team"** to show how university admins are provisioned by support (`raastasupport2026@gmail.com`) and cannot self-register.

## Step 2: Admin Live Fleet Map, Adding a Bus & Creating a Driver Login (90s)
1. Tap **Sign in**, switch the 3-way segmented control to **Admin**, and sign in to **COMSATS University Islamabad, Wah Campus**.
2. On the **Admin Live Fleet Map**, observe all active university buses labeled by number (`BUS 12`, `BUS 7B`, `BUS 3A`), test the status filter chips (`All`, `On trip`, `Delayed`, `Not started`, `Signal lost`), and tap `Bus 12` to focus on its route and next-stop ETA.
3. Tap **+ Add Bus** to add `Bus 15A` (`RWP-5511`, capacity `52`).
4. Tap **+ Driver Login**, create driver `rashid.bus15` (`0311 5556677`), and show the **one-time Driver Credentials dialog** with **Copy** and **Share via WhatsApp** buttons (explaining the database `driver_credentials_valid()` password hash snapshot lock).

## Step 3: Driver Console — Starting a Trip, Live GPS Replay & Reporting a Delay (90s)
1. Sign out, tap **Sign in**, switch to the **Driver** tab, and sign in with Driver Login ID `tariq.bus12` (or `sajjad.bus7b`).
2. Show the **Driver Info** tab to confirm drivers have **no change-password UI**.
3. On the **Trip Console** tab, select **Outbound (Pick-up)** and tap **Start Trip & Broadcast Live Location** (or toggle **Demo GPS Replay** to watch the bus cruise along GT Road and count down stop ETAs automatically).
4. Tap **Arrived at <Stop>** to advance a stop, and tap **Report Delay** (`+10 min • Traffic`) to broadcast a live delay alert to the Admin Fleet Map and all students on Bus 12.

## Step 4: Student Onboarding, Single-Bus Live ETAs & "Missed the Bus?" Catch-Up Helper (90s)
1. Sign out, tap **Sign in**, keep the **Student** tab selected, enter phone `0300 1234567`, tap **Send OTP**, enter `123456`, and tap **New Student Setup** to walk through the 4-step **Student Onboarding Wizard** (`Name -> COMSATS Wah + Join Code CUIWAH2026 -> Bus 12 -> Tarnol Phatak Stop`).
2. On the Student dashboard, point out that the student sees **ONLY Bus 12** (never other buses or other universities), with their boarding stop ETA highlighted at the top, full stop timeline chips, and Driver Call + WhatsApp buttons.
3. Tap **"Missed the bus?"** on the map to open the **Catch-Up Helper** sheet: toggle between **Walk (`1.3 m/s`)** and **Bike / Ride (`6.0 m/s`)** to see the **★ Recommended** downstream stop (`Can make it`, `Tight`, `Can't make it`) and tap **Directions to this stop**.
