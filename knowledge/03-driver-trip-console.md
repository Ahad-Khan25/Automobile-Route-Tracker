# Driver Guide: Starting Trips, Adaptive GPS Broadcast, Stop Arrivals & Delay Reports

## Signing In as a Driver
1. Drivers do not sign up or use OTP. Your University Transport Admin creates your **Driver Login ID** (e.g., `tariq.bus12`) and password.
2. Open UniBus, tap **Sign in**, switch the 3-way segmented control to **Driver**, and enter your Driver Login ID and password.
3. Keep **"Keep me signed in"** enabled. UniBus will **never** auto-sign-out a driver while a trip is active.

## Starting & Running a Trip
1. On the **Trip Console** tab, review your assigned bus number, number plate, and route.
2. Choose the trip direction:
   - **Outbound (Morning Pick-up)**: Visits stops in ascending sequence (`1 -> N`) toward the university campus.
   - **Inbound (Afternoon Drop)**: Visits stops in reverse sequence (`N -> 1`) from the campus back to the city terminals.
3. Tap **Start Trip & Broadcast Live Location**:
   - The university Admin immediately receives a `"Bus 12 left <Stop>"` notification and sees your bus live on the Fleet Map.
   - All students assigned to your bus receive a `"Bus 12 is on the way!"` notification.
4. **Adaptive GPS & Offline Outbox**:
   - While moving (`speed > 1.5 m/s`), GPS pings publish every `4 seconds`; while idle, every `20 seconds`.
   - If mobile data drops, pings are buffered locally (up to 500 fixes) and flushed in order when connectivity returns.
5. **Auto & Manual Stop Arrival**:
   - Entering within `50 meters` of the next stop automatically marks the stop as arrived and advances the next-stop pointer.
   - You can also tap **"Arrived at <Stop Name>"** manually at any time.
6. **Reporting a Delay**:
   - Tap **Report Delay**, select a reason (`Traffic`, `Breakdown`, `Weather`, `Other`) and estimated minutes (`+5m`, `+10m`, `+15m`, `+25m`). Live student ETAs and the Admin Fleet Map update immediately.
7. **Demo GPS Replay**:
   - For indoor testing or evaluation, toggle the **Demo GPS Replay** chip at the top of the Trip Console to simulate smooth 41 km/h driving along the route polyline.
8. Tap **End Trip** when you reach the final terminal stop.
