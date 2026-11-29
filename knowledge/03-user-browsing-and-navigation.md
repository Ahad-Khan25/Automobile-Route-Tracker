# User Browsing, Search, and Navigation Guide

## Browsing Sections, Search, and Location Details
Students and visitors use the **User Shell** to explore their university campus:
1. **Home & Browse Tabs**: View all campus **Sections** (**Lecture Rooms**, **Examination Halls**, **Teachers' Offices**, **Labs**, and **Facilities**) along with the location count in each Section.
2. **Instant Search**: Type a room number (`A-101`, `LAB-104`), building name (`Academic Block A`), teacher name (`Dr. Tariq Mahmood`, `Prof. Ayesha Siddiqui`), or facility keyword (`Library`, `Cafeteria`). The synchronous search engine matches across names, room numbers, buildings, descriptions, Section names, and teacher keywords, ranking exact and prefix name matches first.
3. **Location Details**: Tap any Location to view its Section badge, Building, Floor, Room Number, **On-site verified** or **Imported** badge, full description, an interactive mini-map preview, and the primary **Navigate** button.

## Starting Navigation, Starting Point Options, and Simulation Mode
Tap **Navigate** on any Location Details screen to launch full-screen map guidance:
1. **Starting point Options**:
   - **Current GPS Location**: Uses your phone's live GPS fix and draws a **dashed connector** from your position to the nearest point on the official campus Route polyline.
   - **Choose a Location**: Pick any existing campus Location (e.g., `Main Campus Gate` or `Student Courtyard Cafeteria`) as your Starting point.
   - **Tap on Map**: Tap any custom point on the map to start navigation from there.
2. **Turn-by-Turn Steps, Off-Route Detection, and Arrival**:
   - The bottom sheet displays remaining distance (meters), walking ETA (`1.3 m/s`), current turn maneuver (`start`, `straight`, `slight_left`, `left`, `sharp_left`, `slight_right`, `right`, `sharp_right`, `arrive`), and an expandable step list that incorporates Admin floor/stair instructions.
   - If you stray more than **30 meters** off the path, an **Off-route banner** appears and automatically recalculates the path from your current position.
   - Within **15 meters** of the destination, the **Arrived** dialog celebrates arrival.
3. **Simulation Mode (1-Tap Demo)**: Toggle **Simulate** on the Navigation screen to animate a virtual user marker along the connector and route polyline at ~10x walking speed, triggering live step progression, distance/ETA countdown, and arrival anywhere.

## Ask Navigator and Realtime Messages with Admin
1. **Ask Navigator**: Reachable from **both** the User Home and Admin Dashboard, Ask Navigator answers questions about how Campus Navigator works using Retrieval-Augmented Generation (RAG) with source chips.
2. **Contact Admin & Realtime Messages**: If Ask Navigator cannot find an answer in the guide or you need campus help, tap **Contact Admin** (or open the **Messages** tab) to create a live support thread. Messages sync instantly via Supabase Realtime with unread badges.
