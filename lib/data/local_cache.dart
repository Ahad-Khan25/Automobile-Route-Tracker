import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import 'models.dart';

/// Offline cache backed by [SharedPreferences].
class LocalCache {
  LocalCache._();

  static const String _kProfileKey = 'campus_nav_cached_profile_v1';
  static const String _kSectionsKey = 'campus_nav_cached_sections_v1';
  static const String _kLocationsKey = 'campus_nav_cached_locations_v1';
  static const String _kRoutesKey = 'campus_nav_cached_routes_v1';
  static const String _kOutboxKey = 'campus_nav_pending_captures_outbox_v1';

  static Future<void> savePendingCaptures(List<PendingCapture> list) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (list.isEmpty) {
        await prefs.remove(_kOutboxKey);
      } else {
        final encoded = jsonEncode(list.map((p) => p.toJson()).toList());
        await prefs.setString(_kOutboxKey, encoded);
      }
    } catch (_) {}
  }

  static Future<List<PendingCapture>> loadPendingCaptures() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_kOutboxKey);
      if (raw == null || raw.isEmpty) return const <PendingCapture>[];
      final decoded = jsonDecode(raw) as List;
      return decoded
          .whereType<Map>()
          .map((m) => PendingCapture.fromJson(Map<String, dynamic>.from(m)))
          .toList();
    } catch (_) {
      return const <PendingCapture>[];
    }
  }

  static Future<void> saveProfile(AppUser? user) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (user == null) {
        await prefs.remove(_kProfileKey);
      } else {
        await prefs.setString(_kProfileKey, jsonEncode(user.toJson()));
      }
    } catch (_) {}
  }

  static Future<AppUser?> loadProfile() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_kProfileKey);
      if (raw == null || raw.isEmpty) return null;
      return AppUser.fromJson(
        Map<String, dynamic>.from(jsonDecode(raw) as Map),
      );
    } catch (_) {
      return null;
    }
  }

  static Future<void> saveSections(List<Section> sections) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final list = sections.map((s) => s.toJson()).toList();
      await prefs.setString(_kSectionsKey, jsonEncode(list));
    } catch (_) {}
  }

  static Future<List<Section>?> loadSections() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_kSectionsKey);
      if (raw == null || raw.isEmpty) return null;
      final decoded = jsonDecode(raw) as List;
      return decoded
          .whereType<Map>()
          .map((m) => Section.fromJson(Map<String, dynamic>.from(m)))
          .toList();
    } catch (_) {
      return null;
    }
  }

  static Future<void> saveLocations(List<Location> locations) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final list = locations.map((l) => l.toJson()).toList();
      await prefs.setString(_kLocationsKey, jsonEncode(list));
    } catch (_) {}
  }

  static Future<List<Location>?> loadLocations() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_kLocationsKey);
      if (raw == null || raw.isEmpty) return null;
      final decoded = jsonDecode(raw) as List;
      return decoded
          .whereType<Map>()
          .map((m) => Location.fromJson(Map<String, dynamic>.from(m)))
          .toList();
    } catch (_) {
      return null;
    }
  }

  static Future<void> saveRoutes(Map<String, RouteInfo> routesByLoc) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final map = <String, dynamic>{};
      for (final entry in routesByLoc.entries) {
        map[entry.key] = entry.value.toJson();
      }
      await prefs.setString(_kRoutesKey, jsonEncode(map));
    } catch (_) {}
  }

  static Future<Map<String, RouteInfo>?> loadRoutes() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_kRoutesKey);
      if (raw == null || raw.isEmpty) return null;
      final decoded = Map<String, dynamic>.from(jsonDecode(raw) as Map);
      final res = <String, RouteInfo>{};
      for (final entry in decoded.entries) {
        if (entry.value is Map) {
          res[entry.key] = RouteInfo.fromJson(
            Map<String, dynamic>.from(entry.value as Map),
          );
        }
      }
      return res;
    } catch (_) {
      return null;
    }
  }
}
