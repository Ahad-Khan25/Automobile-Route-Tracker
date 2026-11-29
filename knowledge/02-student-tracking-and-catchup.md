# Student Guide: Phone OTP Sign-In, Live Stop ETAs & Missed-Bus Catch-Up Helper

## How Students Sign In & Onboard
1. On the Welcome screen, tap **Sign in** and select the **Student** tab.
2. Choose your country code (defaults to `+92` Pakistan) and enter your mobile number (`0300 1234567`, `+923001234567`, or `3001234567` are all automatically normalized to E.164).
3. Enter the 6-digit SMS OTP verification code.
4. On your first sign-in, complete the 4-step **Student Onboarding Wizard**:
   - **Step 1**: Enter your Full Name.
   - **Step 2**: Search for your university (e.g., *COMSATS University Islamabad, Wah Campus* or *FAST-NUCES Islamabad Campus*) and enter the **University Join Code** issued by your transport office (e.g., `CUIWAH2026` or `FASTISB2026`).
   - **Step 3**: Choose your assigned Bus (e.g., `Bus 12`, `Bus 7B`, `Bus 3A`).
   - **Step 4**: Choose your regular morning Boarding Stop (e.g., *Tarnol Phatak Stop*).

## How Live Stop ETAs Work
- When your driver starts an **Outbound (Morning Pick-up)** or **Inbound (Afternoon Drop)** trip, the bus marker moves smoothly along the route polyline and rotates with its heading.
- **Next Stop Banner**: Shows the stop the bus is currently heading toward and its live ETA.
- **Your Boarding Stop ETA**: Highlighted prominently on your dashboard card (`Arriving` when under 1 minute, or `~N min`).
- **Stop Timeline**: Lists every stop on the route in trip order (`seq` ascending for outbound morning pick-up; reversed for inbound afternoon drop) with `Passed`, `Next`, and upcoming live or scheduled ETAs.
- **Stale / Signal Lost**: If no GPS ping is received for `> 90 seconds`, the ETA shows `last seen Xm ago`. After `> 5 minutes` (`300s`), the status pill switches to **Signal Lost**.

## "Missed the Bus?" Catch-Up Helper
If you missed the bus at your boarding stop:
1. Tap the **"Missed the bus?"** button on your live bus map card.
2. Select how you can travel to a downstream stop: **Walk (`1.3 m/s`)** or **Bike / Ride (`6.0 m/s`)**.
3. UniBus compares the bus's live ETA to each remaining stop against your travel time (`straight_line * 1.3 / speed`) and computes your buffer (`slack = bus ETA - your travel time`):
   - **Can make it (`slack > 2 min`, green)**: Safe buffer to catch the bus at this stop. The earliest such stop is marked **★ Recommended**.
   - **Tight (`0..2 min`, amber)**: Close call.
   - **Can't make it (`slack < 0`, red)**: The bus will pass this stop before you arrive.
4. Tap **Directions to this stop** to launch turn-by-turn directions to the recommended catch-up stop. Your GPS location stays strictly on your device and is never uploaded to the server.
