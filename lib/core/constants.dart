import 'config.dart';

/// Accuracy and Stop Capture constants (shared across contract and UI).
const double kGoodAccuracyM = 15.0;
const double kMaxAcceptableAccuracyM = 50.0;
const double kCampusWarnRadiusM = 50000.0; // Inter-city bus corridor up to 50 km
const double kDuplicateRadiusM = 15.0;
const Duration kCaptureWindow = Duration(seconds: 10);
const Duration kMaxFixAge = Duration(seconds: 10);

/// Standard terminology and default constants shared across UI and logic.
class AppTerms {
  AppTerms._();

  static const String appName = kAppName;
  static const String fleet = 'Fleet';
  static const String bus = 'Bus';
  static const String buses = 'Buses';
  static const String driver = 'Driver';
  static const String drivers = 'Drivers';
  static const String stop = 'Stop';
  static const String stops = 'Stops';
  static const String route = 'Route';
  static const String routes = 'Routes';
  static const String schedule = 'Schedule';
  static const String schedules = 'Schedules';
  static const String student = 'Student';
  static const String students = 'Students';
  static const String section = 'Bus Route';
  static const String sections = 'Bus Routes';
  static const String location = 'Bus Stop';
  static const String locations = 'Bus Stops';
  static const String waypoint = 'Waypoint';
  static const String waypoints = 'Waypoints';
  static const String startingPoint = 'Boarding Stop';
  static const String destination = 'Destination Stop';
  static const String navigate = 'Navigate to Stop';
  static const String askNavigator = 'Ask UniBus';
  static const String messages = 'Messages';
  static const String contactAdmin = 'Contact Admin';
  static const String captureLocation = 'Capture Stop';
  static const String onSiteVerified = 'On-site verified';
  static const String imported = 'Imported';

  static const List<String> defaultSections = <String>[
    'Wah – Taxila Corridor',
    'Rawalpindi Saddar Corridor',
    'Islamabad G-9 / F-8 Corridor',
    'Attock – Kamra Corridor',
    'Hasan Abdal – Haripur Corridor',
  ];

  static const List<String> suggestedQuestions = <String>[
    'How do I track my university bus and see live stop ETAs?',
    'What should I do if I missed my bus? (Catch-Up Helper)',
    'How do students sign in with Phone OTP and University Join Code?',
    'How do drivers start a trip and broadcast live GPS?',
    'How do admins add a bus, create a driver login, and add stops?',
    'How often can a student change their assigned bus?',
  ];
}
