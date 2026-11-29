import 'package:latlong2/latlong.dart';

/// Template for `lib/core/config.dart` (copy to `lib/core/config.dart` or pass `--dart-define`).
const String kAppName = 'UniBus';
const String kAppSlug = 'unibus';

const String kSupabaseUrl = String.fromEnvironment(
  'SUPABASE_URL',
  defaultValue: 'https://bulxsgklfzfvztkxlolp.supabase.co',
);

const String kSupabaseAnonKey = String.fromEnvironment(
  'SUPABASE_ANON_KEY',
  defaultValue: 'sb_publishable_s2pgl9svNONR7iNBJ9upgQ_yRY_VMgL',
);

const String kGoogleMapsApiKey = String.fromEnvironment(
  'GOOGLE_MAPS_API_KEY',
  defaultValue: '',
);

const String kOAuthRedirectUri = 'io.supabase.unibus://login-callback/';
const String kUserAgentPackageName = 'io.supabase.unibus';
const String kOsmTileUrl = 'https://tile.openstreetmap.org/{z}/{x}/{y}.png';
const String kSupportEmail = 'raastasupport2026@gmail.com';
const String kSupportWhatsApp = '923001234567';
const String kSupportPhone = '+923001234567';
const String kSupportHoursText =
    'Support hours: Monday – Friday, 9:00 AM – 5:00 PM (PKT)';
const String kSupportResponseText =
    'Typical verification & response time: 1–2 business days';
const String kSupportAppName = kAppName;
const LatLng kCampusCenter = LatLng(33.7715, 72.7511);
const double kWalkingSpeedMps = 1.3;
const double kRideSpeedMps = 6.0;
const double kDefaultSpeedMps = 8.3;
const double kSimulationSpeedMultiplier = 10.0;
const double kOffRouteThresholdMeters = 100.0;
const double kGeofenceRadiusM = 50.0;
const double kArrivalThresholdMeters = 50.0;
const double kArrivalSpeedMps = 2.0;
const int kPingMovingSec = 4;
const int kPingIdleSec = 20;
const double kGpsRecordMinDistanceMeters = 10.0;
const int kStaleSeconds = 90;
const int kLostSeconds = 300;
const int kApproachingMinutes = 5;
const String kDefaultCountryCode = '+92';
const List<String> kAllowedCountryCodes = <String>[
  '+92',
  '+1',
  '+44',
  '+971',
  '+966',
];
const String kTimezone = 'Asia/Karachi';
