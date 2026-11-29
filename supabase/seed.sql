-- ============================================================================
-- Campus Navigator — Supabase Seed Data (Multi-University + 5 Sections + Routes)
-- Run this AFTER supabase/schema.sql in the Supabase SQL Editor.
-- ============================================================================

-- 1. ADMIN PROVISIONING NOTE (Secure Admin Provisioning - Migration 003)
-- Admins are NEVER seeded in SQL or self-registered.
-- To provision a university admin account, run the support CLI:
--   dart run tool/provision_admin.dart --email <official-email> --name "<Full Name>" --university "FAST-NUCES Islamabad Campus"
--
-- 2. Seed Universities
insert into public.universities (id, name, short_name, domain, center_lat, center_lng)
values
  ('uni-fast-isb', 'FAST-NUCES Islamabad Campus', 'FAST-ISB', 'nu.edu.pk', 33.6844, 73.0479),
  ('uni-nust-isb', 'NUST H-12 Islamabad Campus', 'NUST-H12', 'nust.edu.pk', 33.6425, 72.9930),
  ('uni-comsats-isb', 'COMSATS University Islamabad', 'CUI-ISB', 'comsats.edu.pk', 33.6518, 73.1566)
on conflict (id) do update set
  name = excluded.name,
  short_name = excluded.short_name,
  domain = excluded.domain,
  center_lat = excluded.center_lat,
  center_lng = excluded.center_lng;

-- 3. Seed Sections, Locations (15 across 5 sections), and Routes for FAST-NUCES (uni-fast-isb)
-- Coordinates placed within ~300 m of kCampusCenter (33.6844, 73.0479).
do $$
declare
  v_uni text := 'uni-fast-isb';
  v_c_lat double precision := 33.6844;
  v_c_lng double precision := 73.0479;

  v_sec_lr uuid;
  v_sec_eh uuid;
  v_sec_to uuid;
  v_sec_lab uuid;
  v_sec_fac uuid;

  v_loc uuid;
begin
  -- Clear existing seed sections for clean re-runs
  delete from public.sections where university_id = v_uni;

  -- Create 5 required sections
  insert into public.sections (university_id, name, description, icon, sort_order)
  values (v_uni, 'Lecture Rooms', 'Main academic lecture theatres and smart classrooms across Blocks A and B.', 'class', 1)
  returning id into v_sec_lr;

  insert into public.sections (university_id, name, description, icon, sort_order)
  values (v_uni, 'Examination Halls', 'Centralized examination centres and invigilation halls.', 'assignment', 2)
  returning id into v_sec_eh;

  insert into public.sections (university_id, name, description, icon, sort_order)
  values (v_uni, 'Teachers'' Offices', 'Faculty cabins, department chairs, and academic advisor offices.', 'badge', 3)
  returning id into v_sec_to;

  insert into public.sections (university_id, name, description, icon, sort_order)
  values (v_uni, 'Labs', 'Computer science, AI/Robotics, and electronics research laboratories.', 'biotech', 4)
  returning id into v_sec_lab;

  insert into public.sections (university_id, name, description, icon, sort_order)
  values (v_uni, 'Facilities', 'Central library, student cafeteria, medical centre, and prayer area.', 'local_library', 5)
  returning id into v_sec_fac;

  -- ==========================================================================
  -- SECTION 1: Lecture Rooms (3 locations + routes)
  -- ==========================================================================
  insert into public.locations (university_id, section_id, name, building, floor, room_number, description, keywords, lat, lng)
  values (
    v_uni, v_sec_lr,
    'Lecture Hall A-101 (Main Auditorium)',
    'Academic Block A', 'Ground Floor', 'A-101',
    '200-seat tiered lecture theatre equipped with dual projectors and lecture capture.',
    array['A-101', 'Auditorium', 'CS101', 'Dr. Tariq Mahmood', 'Intro to Computing'],
    v_c_lat + 0.0008, v_c_lng + 0.0006
  ) returning id into v_loc;

  insert into public.routes (university_id, location_id, origin_label, distance_m, method, waypoints)
  values (
    v_uni, v_loc, 'Main Campus Gate', 145.0, 'manual',
    jsonb_build_array(
      jsonb_build_object('lat', v_c_lat, 'lng', v_c_lng, 'instruction', 'Start at Main Campus Gate and head north-east along Central Avenue'),
      jsonb_build_object('lat', v_c_lat + 0.0003, 'lng', v_c_lng + 0.0002, 'instruction', 'Pass the Security Checkpost and keep straight towards Academic Block A'),
      jsonb_build_object('lat', v_c_lat + 0.0006, 'lng', v_c_lng + 0.0003, 'instruction', 'Turn right at the Block A courtyard fountain'),
      jsonb_build_object('lat', v_c_lat + 0.0008, 'lng', v_c_lng + 0.0005, 'instruction', 'Enter Academic Block A Ground Floor main glass doors'),
      jsonb_build_object('lat', v_c_lat + 0.0008, 'lng', v_c_lng + 0.0006, 'instruction', 'Arrive at Lecture Hall A-101 on your left')
    )
  );

  insert into public.locations (university_id, section_id, name, building, floor, room_number, description, keywords, lat, lng)
  values (
    v_uni, v_sec_lr,
    'Smart Classroom A-204',
    'Academic Block A', '1st Floor', 'A-204',
    'Interactive seminar classroom used for Software Engineering and Mobile App Development.',
    array['A-204', 'MAD', 'Flutter', 'Prof. Ayesha Siddiqui', 'Software Engineering'],
    v_c_lat + 0.0011, v_c_lng + 0.0009
  ) returning id into v_loc;

  insert into public.routes (university_id, location_id, origin_label, distance_m, method, waypoints)
  values (
    v_uni, v_loc, 'Main Campus Gate', 180.0, 'manual',
    jsonb_build_array(
      jsonb_build_object('lat', v_c_lat, 'lng', v_c_lng, 'instruction', 'Start from Main Campus Gate and walk down Central Avenue'),
      jsonb_build_object('lat', v_c_lat + 0.0005, 'lng', v_c_lng + 0.0003, 'instruction', 'Continue straight past the campus flagpole'),
      jsonb_build_object('lat', v_c_lat + 0.0008, 'lng', v_c_lng + 0.0006, 'instruction', 'Enter Academic Block A lobby'),
      jsonb_build_object('lat', v_c_lat + 0.0010, 'lng', v_c_lng + 0.0008, 'instruction', 'Take the central stairs to the 1st Floor and turn right'),
      jsonb_build_object('lat', v_c_lat + 0.0011, 'lng', v_c_lng + 0.0009, 'instruction', 'Arrive at Smart Classroom A-204')
    )
  );

  insert into public.locations (university_id, section_id, name, building, floor, room_number, description, keywords, lat, lng)
  values (
    v_uni, v_sec_lr,
    'Lecture Room B-102',
    'Engineering Block B', 'Ground Floor', 'B-102',
    'Medium capacity lecture hall near the east courtyard entrance.',
    array['B-102', 'Calculus', 'Linear Algebra', 'Dr. Bilal Raza'],
    v_c_lat + 0.0005, v_c_lng + 0.0015
  ) returning id into v_loc;

  insert into public.routes (university_id, location_id, origin_label, distance_m, method, waypoints)
  values (
    v_uni, v_loc, 'Main Campus Gate', 195.0, 'manual',
    jsonb_build_array(
      jsonb_build_object('lat', v_c_lat, 'lng', v_c_lng, 'instruction', 'Start at Main Campus Gate and take the east walkway'),
      jsonb_build_object('lat', v_c_lat + 0.0002, 'lng', v_c_lng + 0.0007, 'instruction', 'Walk along the covered arcade towards Engineering Block B'),
      jsonb_build_object('lat', v_c_lat + 0.0004, 'lng', v_c_lng + 0.0012, 'instruction', 'Enter Engineering Block B East Courtyard entrance'),
      jsonb_build_object('lat', v_c_lat + 0.0005, 'lng', v_c_lng + 0.0015, 'instruction', 'Arrive at Lecture Room B-102 (Ground Floor)')
    )
  );

  -- ==========================================================================
  -- SECTION 2: Examination Halls (3 locations + routes)
  -- ==========================================================================
  insert into public.locations (university_id, section_id, name, building, floor, room_number, description, keywords, lat, lng)
  values (
    v_uni, v_sec_eh,
    'Central Examination Hall 1',
    'Examination Complex', 'Ground Floor', 'EH-01',
    'Primary mid-term and final examination venue with 300 individual desks and student lockers outside.',
    array['EH-01', 'Exam Hall 1', 'Final Exam', 'Midterm', 'Lockers'],
    v_c_lat - 0.0009, v_c_lng + 0.0012
  ) returning id into v_loc;

  insert into public.routes (university_id, location_id, origin_label, distance_m, method, waypoints)
  values (
    v_uni, v_loc, 'Main Campus Gate', 175.0, 'manual',
    jsonb_build_array(
      jsonb_build_object('lat', v_c_lat, 'lng', v_c_lng, 'instruction', 'Start at Main Campus Gate and head south-east towards the Examination Complex'),
      jsonb_build_object('lat', v_c_lat - 0.0004, 'lng', v_c_lng + 0.0005, 'instruction', 'Follow the yellow Examination Complex signs along the south lawn'),
      jsonb_build_object('lat', v_c_lat - 0.0007, 'lng', v_c_lng + 0.0009, 'instruction', 'Deposit bags at the student locker area outside the hall'),
      jsonb_build_object('lat', v_c_lat - 0.0009, 'lng', v_c_lng + 0.0012, 'instruction', 'Arrive at Central Examination Hall 1 (EH-01)')
    )
  );

  insert into public.locations (university_id, section_id, name, building, floor, room_number, description, keywords, lat, lng)
  values (
    v_uni, v_sec_eh,
    'Examination Hall 2 (North Wing)',
    'Examination Complex', '1st Floor', 'EH-02',
    'Upper-floor examination hall accessible via the north staircase and elevator.',
    array['EH-02', 'Exam Hall 2', 'North Wing', 'Controller of Examinations'],
    v_c_lat - 0.0012, v_c_lng + 0.0015
  ) returning id into v_loc;

  insert into public.routes (university_id, location_id, origin_label, distance_m, method, waypoints)
  values (
    v_uni, v_loc, 'Main Campus Gate', 210.0, 'manual',
    jsonb_build_array(
      jsonb_build_object('lat', v_c_lat, 'lng', v_c_lng, 'instruction', 'Start at Main Campus Gate and walk south-east'),
      jsonb_build_object('lat', v_c_lat - 0.0005, 'lng', v_c_lng + 0.0007, 'instruction', 'Continue past the south lawn towards the Examination Complex'),
      jsonb_build_object('lat', v_c_lat - 0.0009, 'lng', v_c_lng + 0.0012, 'instruction', 'Enter the Examination Complex North Wing foyer'),
      jsonb_build_object('lat', v_c_lat - 0.0011, 'lng', v_c_lng + 0.0014, 'instruction', 'Take the North Staircase or elevator to the 1st Floor'),
      jsonb_build_object('lat', v_c_lat - 0.0012, 'lng', v_c_lng + 0.0015, 'instruction', 'Arrive at Examination Hall 2 (EH-02)')
    )
  );

  insert into public.locations (university_id, section_id, name, building, floor, room_number, description, keywords, lat, lng)
  values (
    v_uni, v_sec_eh,
    'Computer-Based Testing (CBT) Centre',
    'IT Tower', '2nd Floor', 'CBT-201',
    'Dedicated 120-workstation digital testing centre for coding quizzes and online exams.',
    array['CBT-201', 'Digital Exam', 'Coding Test', 'Online Quiz'],
    v_c_lat - 0.0006, v_c_lng - 0.0010
  ) returning id into v_loc;

  insert into public.routes (university_id, location_id, origin_label, distance_m, method, waypoints)
  values (
    v_uni, v_loc, 'Main Campus Gate', 155.0, 'manual',
    jsonb_build_array(
      jsonb_build_object('lat', v_c_lat, 'lng', v_c_lng, 'instruction', 'Start at Main Campus Gate and head south-west towards IT Tower'),
      jsonb_build_object('lat', v_c_lat - 0.0003, 'lng', v_c_lng - 0.0005, 'instruction', 'Cross the IT Plaza walkway'),
      jsonb_build_object('lat', v_c_lat - 0.0005, 'lng', v_c_lng - 0.0008, 'instruction', 'Enter IT Tower and take the elevator to the 2nd Floor'),
      jsonb_build_object('lat', v_c_lat - 0.0006, 'lng', v_c_lng - 0.0010, 'instruction', 'Arrive at Computer-Based Testing Centre (CBT-201)')
    )
  );

  -- ==========================================================================
  -- SECTION 3: Teachers' Offices (3 locations + routes)
  -- ==========================================================================
  insert into public.locations (university_id, section_id, name, building, floor, room_number, description, keywords, lat, lng)
  values (
    v_uni, v_sec_to,
    'CS Department Chair & Faculty Suite',
    'Faculty Block C', '2nd Floor', 'C-201',
    'Offices of Dr. Tariq Mahmood (HOD CS), Prof. Ayesha Siddiqui, and academic advisors.',
    array['C-201', 'Dr. Tariq Mahmood', 'Prof. Ayesha Siddiqui', 'HOD CS', 'Advisor'],
    v_c_lat + 0.0014, v_c_lng - 0.0007
  ) returning id into v_loc;

  insert into public.routes (university_id, location_id, origin_label, distance_m, method, waypoints)
  values (
    v_uni, v_loc, 'Main Campus Gate', 185.0, 'manual',
    jsonb_build_array(
      jsonb_build_object('lat', v_c_lat, 'lng', v_c_lng, 'instruction', 'Start at Main Campus Gate and head north-west'),
      jsonb_build_object('lat', v_c_lat + 0.0006, 'lng', v_c_lng - 0.0003, 'instruction', 'Follow the shaded pathway towards Faculty Block C'),
      jsonb_build_object('lat', v_c_lat + 0.0011, 'lng', v_c_lng - 0.0005, 'instruction', 'Enter Faculty Block C reception and take stairs to the 2nd Floor'),
      jsonb_build_object('lat', v_c_lat + 0.0014, 'lng', v_c_lng - 0.0007, 'instruction', 'Arrive at CS Department Chair & Faculty Suite (C-201)')
    )
  );

  insert into public.locations (university_id, section_id, name, building, floor, room_number, description, keywords, lat, lng)
  values (
    v_uni, v_sec_to,
    'AI & Data Science Faculty Offices',
    'Faculty Block C', '3rd Floor', 'C-305',
    'Faculty cubicles for Dr. Usman Ghani, Dr. Sara Khan, and graduate teaching assistants.',
    array['C-305', 'Dr. Usman Ghani', 'Dr. Sara Khan', 'AI Faculty', 'Office Hours'],
    v_c_lat + 0.0017, v_c_lng - 0.0009
  ) returning id into v_loc;

  insert into public.routes (university_id, location_id, origin_label, distance_m, method, waypoints)
  values (
    v_uni, v_loc, 'Main Campus Gate', 215.0, 'manual',
    jsonb_build_array(
      jsonb_build_object('lat', v_c_lat, 'lng', v_c_lng, 'instruction', 'Start at Main Campus Gate and walk north-west towards Faculty Block C'),
      jsonb_build_object('lat', v_c_lat + 0.0008, 'lng', v_c_lng - 0.0004, 'instruction', 'Pass the Faculty Garden walkway'),
      jsonb_build_object('lat', v_c_lat + 0.0014, 'lng', v_c_lng - 0.0007, 'instruction', 'Enter Faculty Block C and take the elevator to the 3rd Floor'),
      jsonb_build_object('lat', v_c_lat + 0.0017, 'lng', v_c_lng - 0.0009, 'instruction', 'Arrive at AI & Data Science Faculty Offices (C-305)')
    )
  );

  insert into public.locations (university_id, section_id, name, building, floor, room_number, description, keywords, lat, lng)
  values (
    v_uni, v_sec_to,
    'Electrical Engineering Faculty Wing',
    'Engineering Block B', '2nd Floor', 'B-210',
    'Offices for Dr. Bilal Raza, Dr. Nadia Farooq, and FYP supervision coordinators.',
    array['B-210', 'Dr. Bilal Raza', 'Dr. Nadia Farooq', 'FYP Coordinator'],
    v_c_lat + 0.0009, v_c_lng + 0.0018
  ) returning id into v_loc;

  insert into public.routes (university_id, location_id, origin_label, distance_m, method, waypoints)
  values (
    v_uni, v_loc, 'Main Campus Gate', 205.0, 'manual',
    jsonb_build_array(
      jsonb_build_object('lat', v_c_lat, 'lng', v_c_lng, 'instruction', 'Start at Main Campus Gate and walk east towards Engineering Block B'),
      jsonb_build_object('lat', v_c_lat + 0.0004, 'lng', v_c_lng + 0.0010, 'instruction', 'Follow the Block B corridor to the central staircase'),
      jsonb_build_object('lat', v_c_lat + 0.0007, 'lng', v_c_lng + 0.0015, 'instruction', 'Go up to the 2nd Floor East Wing'),
      jsonb_build_object('lat', v_c_lat + 0.0009, 'lng', v_c_lng + 0.0018, 'instruction', 'Arrive at Electrical Engineering Faculty Wing (B-210)')
    )
  );

  -- ==========================================================================
  -- SECTION 4: Labs (3 locations + routes)
  -- ==========================================================================
  insert into public.locations (university_id, section_id, name, building, floor, room_number, description, keywords, lat, lng)
  values (
    v_uni, v_sec_lab,
    'AI & Robotics Innovation Lab',
    'IT Tower', '1st Floor', 'LAB-104',
    'Equipped with GPU workstations, mobile testing devices, and embedded robotics kits.',
    array['LAB-104', 'AI Lab', 'Robotics', 'GPU', 'Dr. Usman Ghani', 'VisioMAD'],
    v_c_lat - 0.0004, v_c_lng - 0.0013
  ) returning id into v_loc;

  insert into public.routes (university_id, location_id, origin_label, distance_m, method, waypoints)
  values (
    v_uni, v_loc, 'Main Campus Gate', 150.0, 'manual',
    jsonb_build_array(
      jsonb_build_object('lat', v_c_lat, 'lng', v_c_lng, 'instruction', 'Start at Main Campus Gate and head west towards IT Tower'),
      jsonb_build_object('lat', v_c_lat - 0.0002, 'lng', v_c_lng - 0.0006, 'instruction', 'Walk across the IT Tower plaza'),
      jsonb_build_object('lat', v_c_lat - 0.0003, 'lng', v_c_lng - 0.0010, 'instruction', 'Enter IT Tower and take the stairs to the 1st Floor'),
      jsonb_build_object('lat', v_c_lat - 0.0004, 'lng', v_c_lng - 0.0013, 'instruction', 'Arrive at AI & Robotics Innovation Lab (LAB-104)')
    )
  );

  insert into public.locations (university_id, section_id, name, building, floor, room_number, description, keywords, lat, lng)
  values (
    v_uni, v_sec_lab,
    'Mobile & Cloud Systems Lab',
    'IT Tower', '1st Floor', 'LAB-108',
    '60-seat software development lab used for Flutter, Supabase, and cloud practicals.',
    array['LAB-108', 'Mobile Lab', 'Flutter Lab', 'Prof. Ayesha Siddiqui'],
    v_c_lat - 0.0007, v_c_lng - 0.0015
  ) returning id into v_loc;

  insert into public.routes (university_id, location_id, origin_label, distance_m, method, waypoints)
  values (
    v_uni, v_loc, 'Main Campus Gate', 175.0, 'manual',
    jsonb_build_array(
      jsonb_build_object('lat', v_c_lat, 'lng', v_c_lng, 'instruction', 'Start at Main Campus Gate and head west to IT Tower'),
      jsonb_build_object('lat', v_c_lat - 0.0003, 'lng', v_c_lng - 0.0008, 'instruction', 'Enter IT Tower main atrium'),
      jsonb_build_object('lat', v_c_lat - 0.0005, 'lng', v_c_lng - 0.0012, 'instruction', 'Go up to the 1st Floor south corridor'),
      jsonb_build_object('lat', v_c_lat - 0.0007, 'lng', v_c_lng - 0.0015, 'instruction', 'Arrive at Mobile & Cloud Systems Lab (LAB-108)')
    )
  );

  insert into public.locations (university_id, section_id, name, building, floor, room_number, description, keywords, lat, lng)
  values (
    v_uni, v_sec_lab,
    'Digital Logic & Embedded Systems Lab',
    'Engineering Block B', '1st Floor', 'B-115',
    'Hardware oscilloscopes, FPGA boards, and microcontroller workbenches.',
    array['B-115', 'DLD Lab', 'Embedded', 'Dr. Nadia Farooq'],
    v_c_lat + 0.0003, v_c_lng + 0.0019
  ) returning id into v_loc;

  insert into public.routes (university_id, location_id, origin_label, distance_m, method, waypoints)
  values (
    v_uni, v_loc, 'Main Campus Gate', 190.0, 'manual',
    jsonb_build_array(
      jsonb_build_object('lat', v_c_lat, 'lng', v_c_lng, 'instruction', 'Start at Main Campus Gate and follow the east walkway'),
      jsonb_build_object('lat', v_c_lat + 0.0001, 'lng', v_c_lng + 0.0009, 'instruction', 'Continue straight to Engineering Block B'),
      jsonb_build_object('lat', v_c_lat + 0.0002, 'lng', v_c_lng + 0.0015, 'instruction', 'Take the Block B stairs to the 1st Floor lab wing'),
      jsonb_build_object('lat', v_c_lat + 0.0003, 'lng', v_c_lng + 0.0019, 'instruction', 'Arrive at Digital Logic & Embedded Systems Lab (B-115)')
    )
  );

  -- ==========================================================================
  -- SECTION 5: Facilities (3 locations + routes)
  -- ==========================================================================
  insert into public.locations (university_id, section_id, name, building, floor, room_number, description, keywords, lat, lng)
  values (
    v_uni, v_sec_fac,
    'Central Digital Library & Study Commons',
    'Library Building', 'Ground & 1st Floor', 'LIB-01',
    'Quiet study zones, group discussion rooms, printing service, and 24/7 digital archive access.',
    array['LIB-01', 'Library', 'Study Room', 'Printing', 'Books', 'Wi-Fi'],
    v_c_lat + 0.0004, v_c_lng - 0.0016
  ) returning id into v_loc;

  insert into public.routes (university_id, location_id, origin_label, distance_m, method, waypoints)
  values (
    v_uni, v_loc, 'Main Campus Gate', 165.0, 'manual',
    jsonb_build_array(
      jsonb_build_object('lat', v_c_lat, 'lng', v_c_lng, 'instruction', 'Start at Main Campus Gate and turn left onto Library Walk'),
      jsonb_build_object('lat', v_c_lat + 0.0002, 'lng', v_c_lng - 0.0008, 'instruction', 'Continue past the Quiet Lawn benches'),
      jsonb_build_object('lat', v_c_lat + 0.0003, 'lng', v_c_lng - 0.0013, 'instruction', 'Walk up the Library Building front steps'),
      jsonb_build_object('lat', v_c_lat + 0.0004, 'lng', v_c_lng - 0.0016, 'instruction', 'Arrive at Central Digital Library & Study Commons (LIB-01)')
    )
  );

  insert into public.locations (university_id, section_id, name, building, floor, room_number, description, keywords, lat, lng)
  values (
    v_uni, v_sec_fac,
    'Student Courtyard Cafeteria',
    'Student Centre', 'Ground Floor', 'SC-CAFE',
    'Hot meals, coffee bar, indoor/outdoor seating, and student lounge.',
    array['Cafeteria', 'Canteen', 'Food', 'Coffee', 'Lunch', 'Student Centre'],
    v_c_lat - 0.0014, v_c_lng - 0.0004
  ) returning id into v_loc;

  insert into public.routes (university_id, location_id, origin_label, distance_m, method, waypoints)
  values (
    v_uni, v_loc, 'Main Campus Gate', 160.0, 'manual',
    jsonb_build_array(
      jsonb_build_object('lat', v_c_lat, 'lng', v_c_lng, 'instruction', 'Start at Main Campus Gate and head south along Student Walk'),
      jsonb_build_object('lat', v_c_lat - 0.0007, 'lng', v_c_lng - 0.0002, 'instruction', 'Pass the Outdoor Amphitheatre'),
      jsonb_build_object('lat', v_c_lat - 0.0011, 'lng', v_c_lng - 0.0003, 'instruction', 'Enter the Student Centre courtyard patio'),
      jsonb_build_object('lat', v_c_lat - 0.0014, 'lng', v_c_lng - 0.0004, 'instruction', 'Arrive at Student Courtyard Cafeteria (SC-CAFE)')
    )
  );

  insert into public.locations (university_id, section_id, name, building, floor, room_number, description, keywords, lat, lng)
  values (
    v_uni, v_sec_fac,
    'Campus Medical & Student Help Desk',
    'Admin & Student Services Wing', 'Ground Floor', 'ADM-05',
    'First-aid clinic, lost-and-found desk, and visitor reception near the Main Gate.',
    array['ADM-05', 'Medical', 'Clinic', 'First Aid', 'Reception', 'Help Desk'],
    v_c_lat - 0.0003, v_c_lng + 0.0003
  ) returning id into v_loc;

  insert into public.routes (university_id, location_id, origin_label, distance_m, method, waypoints)
  values (
    v_uni, v_loc, 'Main Campus Gate', 60.0, 'manual',
    jsonb_build_array(
      jsonb_build_object('lat', v_c_lat, 'lng', v_c_lng, 'instruction', 'Start at Main Campus Gate reception plaza'),
      jsonb_build_object('lat', v_c_lat - 0.0001, 'lng', v_c_lng + 0.0001, 'instruction', 'Turn right towards the Admin & Student Services Wing'),
      jsonb_build_object('lat', v_c_lat - 0.0002, 'lng', v_c_lng + 0.0002, 'instruction', 'Enter Ground Floor Door 1'),
      jsonb_build_object('lat', v_c_lat - 0.0003, 'lng', v_c_lng + 0.0003, 'instruction', 'Arrive at Campus Medical & Student Help Desk (ADM-05)')
    )
  );
end $$;

-- 4. Seed a Second University (NUST H-12) to demonstrate multi-university tenant isolation
do $$
declare
  v_uni text := 'uni-nust-isb';
  v_c_lat double precision := 33.6425;
  v_c_lng double precision := 72.9930;
  v_sec_lr uuid;
  v_sec_lab uuid;
  v_loc uuid;
begin
  delete from public.sections where university_id = v_uni;

  insert into public.sections (university_id, name, description, icon, sort_order)
  values (v_uni, 'Lecture Rooms', 'SEECS & NBS Smart Classrooms at NUST H-12.', 'class', 1)
  returning id into v_sec_lr;

  insert into public.sections (university_id, name, description, icon, sort_order)
  values (v_uni, 'Labs', 'SINES & SEECS Computing and AI Research Labs.', 'biotech', 2)
  returning id into v_sec_lab;

  insert into public.locations (university_id, section_id, name, building, floor, room_number, description, keywords, lat, lng)
  values (
    v_uni, v_sec_lr,
    'SEECS Seminar Hall',
    'SEECS Block', 'Ground Floor', 'SEECS-01',
    'Main auditorium for computer science lectures and seminars at NUST.',
    array['SEECS', 'Auditorium', 'NUST'],
    v_c_lat + 0.0007, v_c_lng + 0.0005
  ) returning id into v_loc;

  insert into public.routes (university_id, location_id, origin_label, distance_m, method, waypoints)
  values (
    v_uni, v_loc, 'NUST Gate 1', 140.0, 'manual',
    jsonb_build_array(
      jsonb_build_object('lat', v_c_lat, 'lng', v_c_lng, 'instruction', 'Start at NUST Main Boulevard plaza'),
      jsonb_build_object('lat', v_c_lat + 0.0004, 'lng', v_c_lng + 0.0003, 'instruction', 'Follow signs to SEECS Block'),
      jsonb_build_object('lat', v_c_lat + 0.0007, 'lng', v_c_lng + 0.0005, 'instruction', 'Arrive at SEECS Seminar Hall')
    )
  );

  insert into public.locations (university_id, section_id, name, building, floor, room_number, description, keywords, lat, lng)
  values (
    v_uni, v_sec_lab,
    'National Center of AI (NCAI) Lab',
    'SEECS Research Wing', '1st Floor', 'NCAI-102',
    'Deep learning and computer vision research laboratory.',
    array['NCAI', 'AI Lab', 'Computer Vision'],
    v_c_lat + 0.0010, v_c_lng + 0.0008
  ) returning id into v_loc;

  insert into public.routes (university_id, location_id, origin_label, distance_m, method, waypoints)
  values (
    v_uni, v_loc, 'NUST Gate 1', 175.0, 'manual',
    jsonb_build_array(
      jsonb_build_object('lat', v_c_lat, 'lng', v_c_lng, 'instruction', 'Start at NUST Main Boulevard plaza'),
      jsonb_build_object('lat', v_c_lat + 0.0006, 'lng', v_c_lng + 0.0005, 'instruction', 'Enter SEECS Research Wing and take stairs to 1st Floor'),
      jsonb_build_object('lat', v_c_lat + 0.0010, 'lng', v_c_lng + 0.0008, 'instruction', 'Arrive at National Center of AI (NCAI) Lab')
    )
  );
end $$;

-- 5. Mark all seeded locations with capture_source = 'import'
update public.locations
set capture_source = 'import',
    captured_at = coalesce(captured_at, created_at)
where capture_source is null;
