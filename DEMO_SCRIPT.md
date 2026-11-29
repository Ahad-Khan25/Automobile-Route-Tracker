# Campus Navigator — Timed Competition Demo Script (3 Minutes)

**Key Theme to Emphasize to Judges**:
> *"One unified Flutter app with two role-based experiences (Admin and User) sharing a single Material 3 design system, backed by multi-university PostgreSQL Row-Level Security, on-site GPS / Google Maps link Location Capture, pure-Dart turn-by-turn navigation, RAG Ask Navigator, and Realtime Admin-Student Messaging."*

---

## 0:00 – 0:45 | Part 1: Admin Experience & "Capture Location"
1. **Role & University Badge**: Show the **Admin Shell** logged into **FAST-NUCES Islamabad Campus** (`Admin` badge in the header). Point out that multi-university RLS locks this admin strictly to FAST-NUCES so they cannot interfere with NUST or COMSATS data.
2. **Create a Section**: Open **Sections**, create `"Innovation Centres"` (or select `"Labs"`).
3. **Capture Location (On-Site GPS + Google Maps Link)**:
   - Tap **Capture Location**.
   - **Tab 1 (My Location)**: Show the live GPS accuracy meter (`<= 15 m` green), sample counter, and tap **Capture here** to run 10-second inverse-variance weighted averaging (`On-site verified` badge).
   - **Tab 2 (Paste Link)**: Paste a shared Google Maps link (e.g. `Class 9 is here https://maps.app.goo.gl/...` or full place URL with `!3d..!4d..`), tap **Resolve**, and show how the pin coordinates and suggested name populate automatically along with duplicate (`<= 15 m`) and distance sanity checks.
   - Save the location (`"Robotics & Vision Lab"`, Building `IT Tower`, Floor `1st Floor`, Room `LAB-110`, Keywords `Dr. Usman Ghani`).
4. **Record Route**: Open **Route Editor** for the new location, tap 4 waypoints from `Main Campus Gate` to `IT Tower` (adding instruction *"Take the central stairs to the 1st Floor"* on the entrance waypoint) or toggle **Record GPS Track**, and tap **Save**.

---

## 0:45 – 1:45 | Part 2: User Experience, Instant Search & Map Navigation
1. **Live Realtime Sync**: Switch to (or show on second device) the **User Shell**. The newly captured location and section appear **instantly** without refreshing.
2. **Search & Empty States**:
   - Type `"Dr. Usman"` or `"LAB-110"` in the search bar — instant ranked match.
   - Type `"xyz999"` to show the helpful empty-search message (`"No results for 'xyz999'"`) with a shortcut to Ask Navigator / Contact Admin.
3. **Location Details & Navigation**:
   - Open `"Robotics & Vision Lab"` to show its **On-site verified** badge, building/floor/room metadata, and mini-map.
   - Tap **Navigate**.
   - Show the **Starting point** picker (`My location`, `Choose a Location`, `Tap on map`). Pick a point slightly off the main walkway to demonstrate the **dashed connector** snapping to the nearest point on the route polyline.
   - Tap **Simulate** (`10x` walking speed): watch the user marker move smoothly along the path, updating remaining distance, walking ETA, and stepping through *"Head north-east..."*, *"Take the central stairs to the 1st Floor"*, and the **Arrival Dialog**.

---

## 1:45 – 2:30 | Part 3: "Ask Navigator" (RAG Assistant)
1. Open **Ask Navigator** (available on **both** User Home and Admin Dashboard).
2. Ask: *"How do I add a location from a Google Maps link?"* -> Shows grounded numbered steps with source chip `Admin Capture Location Guide`.
3. Ask: *"How does Simulation mode work?"* -> Shows grounded answer from `User Navigation Guide`.
4. Ask an out-of-scope question: *"What is the cafeteria menu next Friday?"* -> Refuses hallucination (`"I couldn't find that in the app guide."`) and highlights the **Contact Admin** escalation button.

---

## 2:30 – 3:00 | Part 4: Realtime Escalation & Admin <-> User Messaging
1. Tap **Contact Admin** inside Ask Navigator to escalate the question into a support thread.
2. Show the **Admin Messages Inbox**: the unread badge increments live in real time.
3. Admin opens the thread (marking student messages read via `mark_thread_read` RPC), replies *"Cafeteria specials are posted at the Student Centre Ground Floor (SC-CAFE)!"*, and marks the thread **Resolved**.
4. Show the reply appearing **instantly** on the student's screen.
