import 'package:latlong2/latlong.dart';

/// Core configuration for Campus Navigator.
/// Uses --dart-define overrides if provided, otherwise falls back to project defaults.
const String kSupabaseUrl = String.fromEnvironment(
  'SUPABASE_URL',
  defaultValue: 'https://fkbdrrojdglxvpzqxuid.supabase.co',
);

const String kSupabaseAnonKey = String.fromEnvironment(
  'SUPABASE_ANON_KEY',
  defaultValue: 'sb_publishable_ovlQoGguovleZQzWsY0GHg_X_BoWNif',
);

/// Optional Google Maps / Geocoding / Places API key (--dart-define=GOOGLE_MAPS_API_KEY=...).
/// When provided, place-name-only Google Maps links are automatically geocoded to coordinates.
const String kGoogleMapsApiKey = String.fromEnvironment(
  'GOOGLE_MAPS_API_KEY',
  defaultValue: '',
);

const String kOAuthRedirectUri = 'io.supabase.campusnav://login-callback/';
const String kUserAgentPackageName = 'io.supabase.campusnav';
const String kOsmTileUrl = 'https://tile.openstreetmap.org/{z}/{x}/{y}.png';

/// Support team contact constants for university registration & admin credential verification.
/// All values are safe placeholders that can be overridden via --dart-define or updated here.
/// If any contact constant is empty, the UI hides that contact tile gracefully.
const String kSupportEmail = String.fromEnvironment(
  'SUPPORT_EMAIL',
  defaultValue: 'raastasupport2026@gmail.com',
);

/// Digits only with country code, no '+' (used for `https://wa.me/<number>`).
const String kSupportWhatsApp = String.fromEnvironment(
  'SUPPORT_WHATSAPP',
  defaultValue: '923001234567',
);

const String kSupportPhone = String.fromEnvironment(
  'SUPPORT_PHONE',
  defaultValue: '+923001234567',
);

const String kSupportHoursText = String.fromEnvironment(
  'SUPPORT_HOURS',
  defaultValue: 'Support hours: Monday – Friday, 9:00 AM – 5:00 PM (PKT)',
);

const String kSupportResponseText = String.fromEnvironment(
  'SUPPORT_RESPONSE_TIME',
  defaultValue: 'Typical verification & response time: 1–2 business days',
);

const String kSupportAppName = 'Campus Navigator';

/// Placeholder campus center coordinate.
/// Seed data is generated within ~300 m of this coordinate.
/// Admin map tools allow re-pinning locations to real positions at any time.
const LatLng kCampusCenter = LatLng(33.6844, 73.0479);

/// Walking speed in meters per second used for ETA calculation.
const double kWalkingSpeedMps = 1.3;

/// Simulation speed multiplier (~10x walking speed).
const double kSimulationSpeedMultiplier = 10.0;

/// Off-route distance threshold in meters.
const double kOffRouteThresholdMeters = 30.0;

/// Arrival distance threshold in meters.
const double kArrivalThresholdMeters = 15.0;

/// Minimum GPS recording step distance in meters.
const double kGpsRecordMinDistanceMeters = 5.0;
