import '../core/config.dart';
import 'models.dart';

/// Built-in seed data and offline/fallback dataset.
/// Placed within ~300 m of [kCampusCenter] (33.6844, 73.0479).
class FakeSeedData {
  FakeSeedData._();

  static final double _cLat = kCampusCenter.latitude;
  static final double _cLng = kCampusCenter.longitude;

  static List<University> get universities => const <University>[
        University(
          id: '11111111-1111-4111-8111-111111111111',
          name: 'COMSATS University Islamabad, Wah Campus',
          shortName: 'CUI-WAH',
          domain: 'comsats.edu.pk',
          centerLat: 33.7836,
          centerLng: 72.7231,
        ),
        University(
          id: '22222222-2222-4222-8222-222222222222',
          name: 'FAST-NUCES Islamabad Campus',
          shortName: 'FAST-ISB',
          domain: 'nu.edu.pk',
          centerLat: 33.6565,
          centerLng: 73.0155,
        ),
        University(
          id: 'uni-fast-isb',
          name: 'FAST-NUCES Islamabad Campus',
          shortName: 'FAST-ISB',
          domain: 'nu.edu.pk',
          centerLat: 33.6844,
          centerLng: 73.0479,
        ),
        University(
          id: 'uni-nust-isb',
          name: 'NUST H-12 Islamabad Campus',
          shortName: 'NUST-H12',
          domain: 'nust.edu.pk',
          centerLat: 33.6425,
          centerLng: 72.9930,
        ),
        University(
          id: 'uni-comsats-isb',
          name: 'COMSATS University Islamabad',
          shortName: 'CUI-ISB',
          domain: 'comsats.edu.pk',
          centerLat: 33.6518,
          centerLng: 73.1566,
        ),
      ];

  static List<Section> get sections => <Section>[
        const Section(
          id: 'sec-lecture-rooms',
          name: 'Lecture Rooms',
          description:
              'Main academic lecture theatres and smart classrooms across Blocks A and B.',
          icon: 'class',
          sortOrder: 1,
          locationCount: 3,
        ),
        const Section(
          id: 'sec-exam-halls',
          name: 'Examination Halls',
          description:
              'Centralized examination centres and invigilation halls.',
          icon: 'assignment',
          sortOrder: 2,
          locationCount: 3,
        ),
        const Section(
          id: 'sec-teachers-offices',
          name: "Teachers' Offices",
          description:
              'Faculty cabins, department chairs, and academic advisor offices.',
          icon: 'badge',
          sortOrder: 3,
          locationCount: 3,
        ),
        const Section(
          id: 'sec-labs',
          name: 'Labs',
          description:
              'Computer science, AI/Robotics, and electronics research laboratories.',
          icon: 'biotech',
          sortOrder: 4,
          locationCount: 3,
        ),
        const Section(
          id: 'sec-facilities',
          name: 'Facilities',
          description:
              'Central library, student cafeteria, medical centre, and prayer area.',
          icon: 'local_library',
          sortOrder: 5,
          locationCount: 3,
        ),
      ];

  static List<Location> get locations => <Location>[
        // 1. Lecture Rooms
        Location(
          id: 'loc-lr-101',
          sectionId: 'sec-lecture-rooms',
          sectionName: 'Lecture Rooms',
          name: 'Lecture Hall A-101 (Main Auditorium)',
          building: 'Academic Block A',
          floor: 'Ground Floor',
          roomNumber: 'A-101',
          description:
              '200-seat tiered lecture theatre equipped with dual projectors and lecture capture.',
          keywords: const <String>[
            'A-101',
            'Auditorium',
            'CS101',
            'Dr. Tariq Mahmood',
            'Intro to Computing',
          ],
          lat: _cLat + 0.0008,
          lng: _cLng + 0.0006,
          hasRoute: true,
          captureSource: 'import',
        ),
        Location(
          id: 'loc-lr-204',
          sectionId: 'sec-lecture-rooms',
          sectionName: 'Lecture Rooms',
          name: 'Smart Classroom A-204',
          building: 'Academic Block A',
          floor: '1st Floor',
          roomNumber: 'A-204',
          description:
              'Interactive seminar classroom used for Software Engineering and Mobile App Development.',
          keywords: const <String>[
            'A-204',
            'MAD',
            'Flutter',
            'Prof. Ayesha Siddiqui',
            'Software Engineering',
          ],
          lat: _cLat + 0.0011,
          lng: _cLng + 0.0009,
          hasRoute: true,
          captureSource: 'import',
        ),
        Location(
          id: 'loc-lr-b102',
          sectionId: 'sec-lecture-rooms',
          sectionName: 'Lecture Rooms',
          name: 'Lecture Room B-102',
          building: 'Engineering Block B',
          floor: 'Ground Floor',
          roomNumber: 'B-102',
          description:
              'Medium capacity lecture hall near the east courtyard entrance.',
          keywords: const <String>[
            'B-102',
            'Calculus',
            'Linear Algebra',
            'Dr. Bilal Raza',
          ],
          lat: _cLat + 0.0005,
          lng: _cLng + 0.0015,
          hasRoute: true,
          captureSource: 'import',
        ),

        // 2. Examination Halls
        Location(
          id: 'loc-eh-main',
          sectionId: 'sec-exam-halls',
          sectionName: 'Examination Halls',
          name: 'Central Examination Hall 1',
          building: 'Examination Complex',
          floor: 'Ground Floor',
          roomNumber: 'EH-01',
          description:
              'Primary mid-term and final examination venue with 300 individual desks and lockers outside.',
          keywords: const <String>[
            'EH-01',
            'Exam Hall 1',
            'Final Exam',
            'Midterm',
            'Lockers',
          ],
          lat: _cLat - 0.0009,
          lng: _cLng + 0.0012,
          hasRoute: true,
          captureSource: 'import',
        ),
        Location(
          id: 'loc-eh-north',
          sectionId: 'sec-exam-halls',
          sectionName: 'Examination Halls',
          name: 'Examination Hall 2 (North Wing)',
          building: 'Examination Complex',
          floor: '1st Floor',
          roomNumber: 'EH-02',
          description:
              'Upper-floor examination hall accessible via the north staircase and elevator.',
          keywords: const <String>[
            'EH-02',
            'Exam Hall 2',
            'North Wing',
            'Controller of Examinations',
          ],
          lat: _cLat - 0.0012,
          lng: _cLng + 0.0015,
          hasRoute: true,
          captureSource: 'import',
        ),
        Location(
          id: 'loc-eh-cbt',
          sectionId: 'sec-exam-halls',
          sectionName: 'Examination Halls',
          name: 'Computer-Based Testing (CBT) Centre',
          building: 'IT Tower',
          floor: '2nd Floor',
          roomNumber: 'CBT-201',
          description:
              'Dedicated 120-workstation digital testing centre for coding quizzes and online exams.',
          keywords: const <String>[
            'CBT-201',
            'Digital Exam',
            'Coding Test',
            'Online Quiz',
          ],
          lat: _cLat - 0.0006,
          lng: _cLng - 0.0010,
          hasRoute: true,
          captureSource: 'import',
        ),

        // 3. Teachers' Offices
        Location(
          id: 'loc-to-cs-hod',
          sectionId: 'sec-teachers-offices',
          sectionName: "Teachers' Offices",
          name: 'CS Department Chair & Faculty Suite',
          building: 'Faculty Block C',
          floor: '2nd Floor',
          roomNumber: 'C-201',
          description:
              'Offices of Dr. Tariq Mahmood (HOD CS), Prof. Ayesha Siddiqui, and academic advisors.',
          keywords: const <String>[
            'C-201',
            'Dr. Tariq Mahmood',
            'Prof. Ayesha Siddiqui',
            'HOD CS',
            'Advisor',
          ],
          lat: _cLat + 0.0014,
          lng: _cLng - 0.0007,
          hasRoute: true,
          captureSource: 'import',
        ),
        Location(
          id: 'loc-to-ai-faculty',
          sectionId: 'sec-teachers-offices',
          sectionName: "Teachers' Offices",
          name: 'AI & Data Science Faculty Offices',
          building: 'Faculty Block C',
          floor: '3rd Floor',
          roomNumber: 'C-305',
          description:
              'Faculty cubicles for Dr. Usman Ghani, Dr. Sara Khan, and graduate teaching assistants.',
          keywords: const <String>[
            'C-305',
            'Dr. Usman Ghani',
            'Dr. Sara Khan',
            'AI Faculty',
            'Office Hours',
          ],
          lat: _cLat + 0.0017,
          lng: _cLng - 0.0009,
          hasRoute: true,
          captureSource: 'import',
        ),
        Location(
          id: 'loc-to-ee-faculty',
          sectionId: 'sec-teachers-offices',
          sectionName: "Teachers' Offices",
          name: 'Electrical Engineering Faculty Wing',
          building: 'Engineering Block B',
          floor: '2nd Floor',
          roomNumber: 'B-210',
          description:
              'Offices for Dr. Bilal Raza, Dr. Nadia Farooq, and FYP supervision coordinators.',
          keywords: const <String>[
            'B-210',
            'Dr. Bilal Raza',
            'Dr. Nadia Farooq',
            'FYP Coordinator',
          ],
          lat: _cLat + 0.0009,
          lng: _cLng + 0.0018,
          hasRoute: true,
          captureSource: 'import',
        ),

        // 4. Labs
        Location(
          id: 'loc-lab-ai',
          sectionId: 'sec-labs',
          sectionName: 'Labs',
          name: 'AI & Robotics Innovation Lab',
          building: 'IT Tower',
          floor: '1st Floor',
          roomNumber: 'LAB-104',
          description:
              'Equipped with GPU workstations, mobile testing devices, and embedded robotics kits.',
          keywords: const <String>[
            'LAB-104',
            'AI Lab',
            'Robotics',
            'GPU',
            'Dr. Usman Ghani',
            'VisioMAD',
          ],
          lat: _cLat - 0.0004,
          lng: _cLng - 0.0013,
          hasRoute: true,
          captureSource: 'import',
        ),
        Location(
          id: 'loc-lab-mobile',
          sectionId: 'sec-labs',
          sectionName: 'Labs',
          name: 'Mobile & Cloud Systems Lab',
          building: 'IT Tower',
          floor: '1st Floor',
          roomNumber: 'LAB-108',
          description:
              '60-seat software development lab used for Flutter, Supabase, and cloud practicals.',
          keywords: const <String>[
            'LAB-108',
            'Mobile Lab',
            'Flutter Lab',
            'Prof. Ayesha Siddiqui',
          ],
          lat: _cLat - 0.0007,
          lng: _cLng - 0.0015,
          hasRoute: true,
          captureSource: 'import',
        ),
        Location(
          id: 'loc-lab-circuits',
          sectionId: 'sec-labs',
          sectionName: 'Labs',
          name: 'Digital Logic & Embedded Systems Lab',
          building: 'Engineering Block B',
          floor: '1st Floor',
          roomNumber: 'B-115',
          description:
              'Hardware oscilloscopes, FPGA boards, and microcontroller workbenches.',
          keywords: const <String>[
            'B-115',
            'DLD Lab',
            'Embedded',
            'Dr. Nadia Farooq',
          ],
          lat: _cLat + 0.0003,
          lng: _cLng + 0.0019,
          hasRoute: true,
          captureSource: 'import',
        ),

        // 5. Facilities
        Location(
          id: 'loc-fac-library',
          sectionId: 'sec-facilities',
          sectionName: 'Facilities',
          name: 'Central Digital Library & Study Commons',
          building: 'Library Building',
          floor: 'Ground & 1st Floor',
          roomNumber: 'LIB-01',
          description:
              'Quiet study zones, group discussion rooms, printing service, and 24/7 digital archive access.',
          keywords: const <String>[
            'LIB-01',
            'Library',
            'Study Room',
            'Printing',
            'Books',
            'Wi-Fi',
          ],
          lat: _cLat + 0.0004,
          lng: _cLng - 0.0016,
          hasRoute: true,
          captureSource: 'import',
        ),
        Location(
          id: 'loc-fac-cafeteria',
          sectionId: 'sec-facilities',
          sectionName: 'Facilities',
          name: 'Student Courtyard Cafeteria',
          building: 'Student Centre',
          floor: 'Ground Floor',
          roomNumber: 'SC-CAFE',
          description:
              'Hot meals, coffee bar, indoor/outdoor seating, and student lounge.',
          keywords: const <String>[
            'Cafeteria',
            'Canteen',
            'Food',
            'Coffee',
            'Lunch',
            'Student Centre',
          ],
          lat: _cLat - 0.0014,
          lng: _cLng - 0.0004,
          hasRoute: true,
          captureSource: 'import',
        ),
        Location(
          id: 'loc-fac-medical',
          sectionId: 'sec-facilities',
          sectionName: 'Facilities',
          name: 'Campus Medical & Student Help Desk',
          building: 'Admin & Student Services Wing',
          floor: 'Ground Floor',
          roomNumber: 'ADM-05',
          description:
              'First-aid clinic, lost-and-found desk, and visitor reception near the Main Gate.',
          keywords: const <String>[
            'ADM-05',
            'Medical',
            'Clinic',
            'First Aid',
            'Reception',
            'Help Desk',
          ],
          lat: _cLat - 0.0003,
          lng: _cLng + 0.0003,
          hasRoute: true,
          captureSource: 'import',
        ),
      ];

  /// Generates a realistic multi-waypoint route from Main Gate (`kCampusCenter`)
  /// to every seeded location, with helpful floor/landmark instructions.
  static Map<String, RouteInfo> get routesByLocationId {
    final map = <String, RouteInfo>{};
    for (final loc in locations) {
      final dLat = loc.lat - _cLat;
      final dLng = loc.lng - _cLng;
      final wps = <Waypoint>[
        Waypoint(
          lat: _cLat,
          lng: _cLng,
          instruction:
              'Start from Main Campus Gate plaza and follow the central walkway',
        ),
        Waypoint(
          lat: _cLat + dLat * 0.35,
          lng: _cLng + dLng * 0.15,
          instruction: 'Walk past the Central Fountain towards ${loc.building}',
        ),
        Waypoint(
          lat: _cLat + dLat * 0.70,
          lng: _cLng + dLng * 0.65,
          instruction: 'Follow the covered corridor signs for ${loc.building}',
        ),
        Waypoint(
          lat: _cLat + dLat * 0.92,
          lng: _cLng + dLng * 0.92,
          instruction: (loc.floor != null &&
                  !loc.floor!.toLowerCase().contains('ground'))
              ? 'Enter ${loc.building} and take the stairs or elevator to ${loc.floor}'
              : 'Enter the main entrance of ${loc.building} (${loc.floor ?? "Ground Floor"})',
        ),
        Waypoint(
          lat: loc.lat,
          lng: loc.lng,
          instruction:
              'Arrive at ${loc.name}${loc.roomNumber != null ? " (Room ${loc.roomNumber})" : ""}',
        ),
      ];
      map[loc.id] = RouteInfo(
        id: 'route-${loc.id}',
        locationId: loc.id,
        originLabel: 'Main Campus Gate',
        waypoints: wps,
        distanceMeters: 165.0,
        method: 'manual',
      );
    }
    return map;
  }

  static List<SupportThread> get threads => <SupportThread>[
        SupportThread(
          id: 'thread-seed-1',
          userId: 'user-demo-1',
          userName: 'Ali Hassan',
          subject: 'Room change for Mobile App Dev exam?',
          status: ThreadStatus.open,
          lastMessageAt: DateTime.now().subtract(const Duration(minutes: 12)),
          unreadCount: 1,
          lastPreview:
              'Yes! It is in Central Examination Hall 1 (EH-01). Route is pinned on the map.',
        ),
      ];

  static Map<String, List<SupportMessage>> get messagesByThreadId =>
      <String, List<SupportMessage>>{
        'thread-seed-1': <SupportMessage>[
          SupportMessage(
            id: 'msg-seed-1',
            threadId: 'thread-seed-1',
            senderId: 'user-demo-1',
            fromAdmin: false,
            read: true,
            body:
                'Assalam-o-Alaikum Admin, can you confirm which hall is hosting the Mobile App Dev midterm today?',
            createdAt: DateTime.now().subtract(const Duration(minutes: 18)),
          ),
          SupportMessage(
            id: 'msg-seed-2',
            threadId: 'thread-seed-1',
            senderId: 'admin-demo-1',
            fromAdmin: true,
            read: false,
            body:
                'Yes! It is in Central Examination Hall 1 (EH-01). Route is pinned on the map.',
            createdAt: DateTime.now().subtract(const Duration(minutes: 12)),
          ),
        ],
      };

  /// Local RAG fallback knowledge matcher when offline or before Edge Function deployment.
  static ({
    String answer,
    List<String> sources,
    bool suggestEscalation,
  }) answerFromLocalKnowledge(String question, {required bool isAdmin}) {
    final q = question.toLowerCase().trim();

    if (q.contains('register as an admin') ||
        q.contains('register as admin') ||
        q.contains('sign up as admin') ||
        q.contains('signup as admin') ||
        q.contains('become an admin') ||
        q.contains('register your university') ||
        q.contains('register my university') ||
        q.contains('admin account') ||
        q.contains('admin access')) {
      return (
        answer:
            '**No, you cannot self-register as an Admin.** Public sign-up (by email or **Continue with Google**) only ever creates a **User** account.\n\n'
            'To register a university for **Admin** access:\n'
            '1. On the **Welcome** screen, tap **"Want to register your university? Contact our support team"**.\n'
            '2. Review the **19-point Registration Requirements Checklist** and the **User Agreement & Terms** (#13–#15).\n'
            '3. Tap **"Send a request"**, submit your university and focal person details, and email your signed **Authorization Letter on university letterhead** (#10) to `raastasupport2026@gmail.com`.\n'
            '4. Once verified by our support team, you will receive Admin credentials to sign in on the **Admin** tab and set a new password on your first login.',
        sources: <String>[
          'Admin Access & University Registration',
          'Authentication & Account Types',
        ],
        suggestEscalation: false,
      );
    }

    if (q.contains('google map') ||
        q.contains('maps link') ||
        q.contains('paste link') ||
        q.contains('short link') ||
        q.contains('plus code') ||
        q.contains('capture location') ||
        q.contains('on-site')) {
      return (
        answer:
            'Admins can add or update a **Location** using **Capture Location** in 4 ways:\n'
            '1. **Paste a Google Maps Link**: Open **Capture Location -> Paste link**, tap **Paste from clipboard** (supports `maps.app.goo.gl` short links, full place pin links, Apple Maps, OpenStreetMap, and Waze), then tap **Resolve**.\n'
            '2. **My Location (On-Site GPS)**: Stand outdoors near the building entrance, wait for the green accuracy meter (`<= 15 m`), and tap **Capture here** to average 10 seconds of GPS fixes for an **On-site verified** badge.\n'
            '3. **Coordinates or Plus Code**: Paste decimal (`33.6844, 73.0479`), DMS (`33°41\'03.8"N 73°02\'52.4"E`), `geo:` URI, or a Plus Code (`8J2VXMV6+4G`).\n'
            '4. **Pick on Map**: Drag or tap the pin directly on the campus map, fill in the **Section** and room details, and tap **Save location**.',
        sources: <String>[
          'Admin Capture Location Guide',
          'Admin Management Guide',
        ],
        suggestEscalation: false,
      );
    }

    if (q.contains('navigate') ||
        q.contains('direction') ||
        q.contains('route') && !q.contains('record')) {
      return (
        answer:
            'To navigate to any campus location:\n'
            '1. Open a **Section** or use the **Search** bar to find a room, teacher, or facility.\n'
            '2. Tap the **Location** to open **Location Details** and preview its mini-map.\n'
            '3. Tap **Navigate** to open the full map with the route polyline and turn-by-turn steps.\n'
            '4. Choose your **Starting point** (My GPS location, another Location, or tap on the map) or toggle **Simulation** to preview guidance.',
        sources: <String>['User Navigation Guide', 'Getting Started'],
        suggestEscalation: false,
      );
    }

    if (q.contains('simulat') || q.contains('demo') || q.contains('fake')) {
      return (
        answer:
            '**Simulation mode** animates a virtual walker along the route at ~10x walking speed so you can preview every turn step, ETA update, and arrival alert anywhere.\n\n'
            '1. Start navigation to any **Destination**.\n'
            '2. Tap the **Simulate** toggle on the Navigation screen.\n'
            '3. Watch the live position marker follow the connector and route polyline to arrival.',
        sources: <String>['User Navigation Guide'],
        suggestEscalation: false,
      );
    }

    if (q.contains('starting point') ||
        q.contains('start point') ||
        q.contains('gps') && !q.contains('record')) {
      return (
        answer:
            'You can choose from three **Starting point** options on the Navigation screen:\n'
            '1. **Current GPS Location**: Uses your phone\'s live location (and automatically snaps to the nearest point on the route).\n'
            '2. **Choose a Location**: Pick any existing campus Location (e.g., Main Gate or Cafeteria) as your origin.\n'
            '3. **Tap on Map**: Tap any custom point on the campus map to draw a dashed connector to the route.',
        sources: <String>['User Navigation Guide', 'Troubleshooting & GPS'],
        suggestEscalation: false,
      );
    }

    if (q.contains('record') ||
        q.contains('waypoint') ||
        q.contains('admin') ||
        q.contains('create') ||
        q.contains('add location') ||
        q.contains('section')) {
      return (
        answer:
            'Admins manage campus data from the **Admin Shell**:\n'
            '1. **Sections**: Create, rename, or delete sections (with confirmation).\n'
            '2. **Locations**: Fill building, floor, room number, teacher keywords, and tap the map or **Use My Location** to pin coordinates.\n'
            '3. **Route Editor**: Either tap the map to add manual **Waypoints** (with custom floor/stair instructions) or tap **Record GPS Track** while walking (>=5 m auto-sampling), then tap **Save**.',
        sources: <String>['Admin Management Guide', 'Route Recording Guide'],
        suggestEscalation: false,
      );
    }

    if (q.contains('search') ||
        q.contains('teacher') ||
        q.contains('room') ||
        q.contains('office')) {
      return (
        answer:
            'The **Search** bar matches across **Location** names, room numbers (e.g. `A-101`, `LAB-104`), buildings, descriptions, **Section** names, and teacher keywords (e.g. `Dr. Tariq`, `Prof. Ayesha`).\n\n'
            'If a room or teacher is not listed yet, tap **Contact Admin** to message the campus administrator directly.',
        sources: <String>['Browsing & Search Guide'],
        suggestEscalation: false,
      );
    }

    if (q.contains('message') ||
        q.contains('contact') ||
        q.contains('chat') ||
        q.contains('support')) {
      return (
        answer:
            'Use the **Messages** tab (or tap **Contact Admin** from Ask Navigator) to start a real-time support thread with the campus Admin.\n'
            '1. Enter a subject and message.\n'
            '2. Replies from the Admin appear live with unread badges.\n'
            '3. Admins can mark threads as **Resolved** or reopen them anytime.',
        sources: <String>['Realtime Messages Guide'],
        suggestEscalation: false,
      );
    }

    if (q.contains('offline') ||
        q.contains('internet') ||
        q.contains('cache') ||
        q.contains('permission')) {
      return (
        answer:
            'Campus Navigator caches **Sections**, **Locations**, and **Routes** on your device so you can browse and navigate even when offline.\n'
            '- If GPS permission is denied, you can still pick a **Starting point** manually or run **Simulation** mode.',
        sources: <String>['Troubleshooting & Offline Mode'],
        suggestEscalation: false,
      );
    }

    return (
      answer:
          "I couldn't find that in the Campus Navigator guide. You can tap **Contact Admin** below to escalate your question directly to the campus team.",
      sources: const <String>[],
      suggestEscalation: true,
    );
  }
}
