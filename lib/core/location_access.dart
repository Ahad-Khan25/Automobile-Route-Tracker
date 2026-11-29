import 'package:geolocator/geolocator.dart';
import '../data/models.dart';

/// Production-grade location permission and GPS service manager.
///
/// Ensures that whenever a user or admin has not granted location access
/// or has GPS turned off:
/// 1. The app can re-prompt the OS permission dialog ([checkAndRequest]).
/// 2. Displays a clear, actionable message explaining why location access is required.
/// 3. Takes the user directly to their mobile settings ([openBestSettings],
///    [openAppSettings], or [openLocationSettings]) to enable location access.
class LocationAccessResult {
  final LocPermission permission;
  final String? message;
  final bool canOpenAppSettings;
  final bool canOpenLocationSettings;

  const LocationAccessResult({
    required this.permission,
    this.message,
    this.canOpenAppSettings = false,
    this.canOpenLocationSettings = false,
  });

  bool get isGranted =>
      permission == LocPermission.granted ||
      permission == LocPermission.reducedAccuracy;
}

class LocationAccessHelper {
  LocationAccessHelper._();

  /// Checks GPS services and app location permission, prompting the user if not yet granted.
  static Future<LocationAccessResult> checkAndRequest({
    bool requestPreciseIfReduced = false,
  }) async {
    try {
      final serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        return const LocationAccessResult(
          permission: LocPermission.servicesOff,
          message:
              'Location services (GPS) are turned off. Location access is required for live campus navigation and route capture. Please tap "Open Location Settings" to turn on GPS.',
          canOpenLocationSettings: true,
        );
      }

      LocationPermission perm = await Geolocator.checkPermission();
      if (perm == LocationPermission.denied) {
        // Prompt the user via the OS permission dialog
        perm = await Geolocator.requestPermission();
      }

      if (perm == LocationPermission.denied) {
        return const LocationAccessResult(
          permission: LocPermission.denied,
          message:
              'Location access is required to show your live position on the campus map. Please tap "Grant Location Access" to allow permission, or open App Settings.',
          canOpenAppSettings: true,
        );
      }

      if (perm == LocationPermission.deniedForever) {
        return const LocationAccessResult(
          permission: LocPermission.deniedForever,
          message:
              'Location permission is disabled for Campus Navigator. Please tap "Open Phone Settings" and set Location Permission to "While using the app".',
          canOpenAppSettings: true,
        );
      }

      // Check whether the user only granted approximate/reduced accuracy
      try {
        LocationAccuracyStatus acc = await Geolocator.getLocationAccuracy();
        if (acc == LocationAccuracyStatus.reduced && requestPreciseIfReduced) {
          acc = await Geolocator.requestTemporaryFullAccuracy(
            purposeKey: 'CampusCapture',
          );
        }
        if (acc == LocationAccuracyStatus.reduced) {
          return const LocationAccessResult(
            permission: LocPermission.reducedAccuracy,
            message:
                'Approximate location is active. For accurate building-entrance guidance, enable "Precise Location" in your phone settings.',
            canOpenAppSettings: true,
          );
        }
      } catch (_) {}

      return const LocationAccessResult(
        permission: LocPermission.granted,
      );
    } catch (_) {
      return const LocationAccessResult(
        permission: LocPermission.denied,
        message:
            'Location access is required. Please enable location permissions in your mobile settings.',
        canOpenAppSettings: true,
      );
    }
  }

  /// Opens the most appropriate phone settings screen for [permission]:
  /// - [LocPermission.servicesOff] -> Device Location/GPS Settings
  /// - Otherwise -> App Permission Settings
  static Future<bool> openBestSettings(LocPermission permission) async {
    try {
      if (permission == LocPermission.servicesOff) {
        return await Geolocator.openLocationSettings();
      }
      return await Geolocator.openAppSettings();
    } catch (_) {
      return false;
    }
  }

  static Future<bool> openAppSettings() async {
    try {
      return await Geolocator.openAppSettings();
    } catch (_) {
      return false;
    }
  }

  static Future<bool> openLocationSettings() async {
    try {
      return await Geolocator.openLocationSettings();
    } catch (_) {
      return false;
    }
  }
}
