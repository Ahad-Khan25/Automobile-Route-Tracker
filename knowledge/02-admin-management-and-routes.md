# Admin Management and Route Recording Guide

## Creating, Renaming, and Deleting Sections
In the Admin Shell, open the **Sections** tab to organize campus categories. By default, campuses include five core Sections: **Lecture Rooms**, **Examination Halls**, **Teachers' Offices**, **Labs**, and **Facilities**.
1. **Create a Section**: Tap the add button, enter a unique Section name and optional description, and save. The new Section broadcasts live to all connected students via Supabase Realtime.
2. **Rename a Section**: Tap edit on any Section card to update its title or description.
3. **Delete a Section**: Tapping delete always displays a **Confirmation Dialog** warning that deleting a Section also permanently deletes its N Locations and their associated Routes (`ON DELETE CASCADE`).

## Adding, Editing, and Deleting Locations
Open the **Locations** tab in the Admin Shell to manage individual places within each Section:
1. Fill in the **Name** (required, 1–100 characters), select a **Section**, and provide the **Building**, **Floor**, **Room Number** (e.g., `A-101`, `LAB-104`), **Description**, and searchable **Keywords** (such as teacher names like `Dr. Tariq Mahmood` or course codes).
2. Pin coordinates using **Capture Location** (live averaged GPS, pasted Google Maps link, coordinates/Plus Code, or map pin).
3. Deleting a Location prompts a confirmation dialog before removal.

## Recording a Route by GPS vs. Manual Waypoints
Admins can attach an official campus **Route** to any Location from the **Route Editor**:
1. **Manual Waypoints (Tap on Map)**: Tap along the campus walkways on the map from the origin (e.g., `Main Campus Gate`) to the destination entrance. You can undo the last Waypoint, clear the path, or add a custom **Waypoint Instruction** (e.g., *"Enter Academic Block A and take the central stairs to the 1st Floor"*).
2. **Record GPS Track**: Tap **Record GPS track (Start)** and walk the route physically. The app samples a new Waypoint automatically every time you move at least **5 meters**. Tap **Stop** when you arrive, preview the computed distance, and tap **Save**. Saving overwrites any previous route for that Location.
