import 'package:latlong2/latlong.dart';
import '../core/constants.dart';
import '../core/geo_utils.dart';
import '../core/eta/eta_engine.dart';

enum LoadState { loading, ready, empty, error }

enum UserRole {
  user, // student / default alias for backward compatibility
  driver,
  admin;

  static const UserRole student = UserRole.user;

  bool get isStudent => this == UserRole.user;
  bool get isDriver => this == UserRole.driver;
  bool get isAdmin => this == UserRole.admin;

  String toDbString() {
    switch (this) {
      case UserRole.admin:
        return 'admin';
      case UserRole.driver:
        return 'driver';
      case UserRole.user:
        return 'student';
    }
  }

  static UserRole fromDbString(String? raw) {
    switch ((raw ?? '').trim().toLowerCase()) {
      case 'admin':
      case 'platform_admin':
        return UserRole.admin;
      case 'driver':
        return UserRole.driver;
      case 'student':
      case 'user':
      default:
        return UserRole.user;
    }
  }
}

enum AuthStatus {
  unknown,
  signedOut,
  signedIn,
  needsOnboarding,
  needsPasswordChange,
  needsMfaEnroll,
  needsMfaVerify,
}

enum CaptureSource {
  gps,
  mapsLink,
  coordinates,
  mapPin,
  plusCode;

  String toDbString() {
    switch (this) {
      case CaptureSource.gps:
        return 'gps';
      case CaptureSource.mapsLink:
        return 'maps_link';
      case CaptureSource.coordinates:
        return 'coordinates';
      case CaptureSource.mapPin:
        return 'map_pin';
      case CaptureSource.plusCode:
        return 'plus_code';
    }
  }

  static CaptureSource fromDbString(String? value) {
    switch (value) {
      case 'gps':
        return CaptureSource.gps;
      case 'maps_link':
        return CaptureSource.mapsLink;
      case 'coordinates':
        return CaptureSource.coordinates;
      case 'plus_code':
        return CaptureSource.plusCode;
      case 'map_pin':
      default:
        return CaptureSource.mapPin;
    }
  }
}

enum CaptureStatus {
  idle,
  needsPermission,
  servicesOff,
  acquiring,
  ready,
  resolving,
  error,
}

enum LocPermission {
  granted,
  denied,
  deniedForever,
  reducedAccuracy,
  servicesOff,
  unknown,
}

class CapturedPoint {
  final double lat;
  final double lng;
  final double? accuracyM;
  final CaptureSource source;
  final int samples;
  final String? suggestedName;
  final List<String> warnings;

  const CapturedPoint({
    required this.lat,
    required this.lng,
    this.accuracyM,
    required this.source,
    this.samples = 1,
    this.suggestedName,
    this.warnings = const <String>[],
  });

  LatLng get latLng => LatLng(lat, lng);

  bool get verifiedOnSite =>
      source == CaptureSource.gps && (accuracyM ?? 999.0) <= kGoodAccuracyM;

  CapturedPoint copyWith({
    double? lat,
    double? lng,
    double? accuracyM,
    CaptureSource? source,
    int? samples,
    String? suggestedName,
    List<String>? warnings,
  }) {
    return CapturedPoint(
      lat: lat ?? this.lat,
      lng: lng ?? this.lng,
      accuracyM: accuracyM ?? this.accuracyM,
      source: source ?? this.source,
      samples: samples ?? this.samples,
      suggestedName: suggestedName ?? this.suggestedName,
      warnings: warnings ?? this.warnings,
    );
  }
}

class PendingCapture {
  final String id;
  final String universityId;
  final String name;
  final String sectionId;
  final String? building;
  final String? floor;
  final String? roomNumber;
  final String? description;
  final List<String> keywords;
  final double lat;
  final double lng;
  final double? accuracyM;
  final String captureSource;
  final DateTime capturedAt;
  final String? lastError;

  const PendingCapture({
    required this.id,
    this.universityId = 'uni-fast-isb',
    required this.name,
    required this.sectionId,
    this.building,
    this.floor,
    this.roomNumber,
    this.description,
    this.keywords = const <String>[],
    required this.lat,
    required this.lng,
    this.accuracyM,
    required this.captureSource,
    required this.capturedAt,
    this.lastError,
  });

  PendingCapture copyWith({String? lastError}) {
    return PendingCapture(
      id: id,
      universityId: universityId,
      name: name,
      sectionId: sectionId,
      building: building,
      floor: floor,
      roomNumber: roomNumber,
      description: description,
      keywords: keywords,
      lat: lat,
      lng: lng,
      accuracyM: accuracyM,
      captureSource: captureSource,
      capturedAt: capturedAt,
      lastError: lastError,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'id': id,
        'university_id': universityId,
        'name': name,
        'section_id': sectionId,
        'building': building,
        'floor': floor,
        'room_number': roomNumber,
        'description': description,
        'keywords': keywords,
        'lat': lat,
        'lng': lng,
        'accuracy_m': accuracyM,
        'capture_source': captureSource,
        'captured_at': capturedAt.toIso8601String(),
        'last_error': lastError,
      };

  factory PendingCapture.fromJson(Map<String, dynamic> json) {
    final rawKw = json['keywords'];
    return PendingCapture(
      id: (json['id'] ?? '').toString(),
      universityId:
          (json['university_id'] ?? 'uni-fast-isb').toString(),
      name: (json['name'] ?? '').toString(),
      sectionId: (json['section_id'] ?? '').toString(),
      building: json['building'] as String?,
      floor: json['floor'] as String?,
      roomNumber: json['room_number'] as String?,
      description: json['description'] as String?,
      keywords: rawKw is List
          ? rawKw.map((e) => e.toString()).toList()
          : const <String>[],
      lat: (json['lat'] as num?)?.toDouble() ?? 0.0,
      lng: (json['lng'] as num?)?.toDouble() ?? 0.0,
      accuracyM: (json['accuracy_m'] as num?)?.toDouble(),
      captureSource: (json['capture_source'] ?? 'gps').toString(),
      capturedAt: DateTime.tryParse((json['captured_at'] ?? '').toString()) ??
          DateTime.now(),
      lastError: json['last_error'] as String?,
    );
  }
}

class University {
  final String id;
  final String name;
  final String shortName;
  final String? domain;
  final double centerLat;
  final double centerLng;

  const University({
    required this.id,
    required this.name,
    required this.shortName,
    this.domain,
    required this.centerLat,
    required this.centerLng,
  });

  LatLng get center => LatLng(centerLat, centerLng);

  Map<String, dynamic> toJson() => <String, dynamic>{
        'id': id,
        'name': name,
        'short_name': shortName,
        'domain': domain,
        'center_lat': centerLat,
        'center_lng': centerLng,
      };

  factory University.fromJson(Map<String, dynamic> json) {
    return University(
      id: (json['id'] ?? 'uni-main').toString(),
      name: (json['name'] ?? 'Main University Campus').toString(),
      shortName: (json['short_name'] ?? json['shortName'] ?? 'MAIN').toString(),
      domain: json['domain'] as String?,
      centerLat: (json['center_lat'] as num?)?.toDouble() ??
          (json['centerLat'] as num?)?.toDouble() ??
          33.6844,
      centerLng: (json['center_lng'] as num?)?.toDouble() ??
          (json['centerLng'] as num?)?.toDouble() ??
          73.0479,
    );
  }
}

class AppUser {
  final String id;
  final String email;
  final String? phone;
  final String fullName;
  final UserRole role;
  final String? avatarUrl;
  final String universityId;
  final String universityName;
  final bool mustChangePassword;
  final bool isActive;
  final DateTime? tempExpiresAt;
  final String? orgName;
  final String? assignedBusId;
  final String? boardingStopId;
  final String? driverLoginId;
  final bool driverCredentialsLocked;

  const AppUser({
    required this.id,
    required this.email,
    this.phone,
    required this.fullName,
    required this.role,
    this.avatarUrl,
    this.universityId = '11111111-1111-4111-8111-111111111111',
    this.universityName = 'COMSATS University Islamabad, Wah Campus',
    this.mustChangePassword = false,
    this.isActive = true,
    this.tempExpiresAt,
    this.orgName,
    this.assignedBusId,
    this.boardingStopId,
    this.driverLoginId,
    this.driverCredentialsLocked = false,
  });

  bool get isAdmin => role == UserRole.admin && isActive && !mustChangePassword;
  bool get isDriver => role == UserRole.driver && isActive;
  bool get isStudent => role == UserRole.user && isActive;

  AppUser copyWith({
    String? id,
    String? email,
    String? phone,
    String? fullName,
    UserRole? role,
    String? avatarUrl,
    String? universityId,
    String? universityName,
    bool? mustChangePassword,
    bool? isActive,
    DateTime? tempExpiresAt,
    String? orgName,
    String? assignedBusId,
    String? boardingStopId,
    String? driverLoginId,
    bool? driverCredentialsLocked,
  }) {
    return AppUser(
      id: id ?? this.id,
      email: email ?? this.email,
      phone: phone ?? this.phone,
      fullName: fullName ?? this.fullName,
      role: role ?? this.role,
      avatarUrl: avatarUrl ?? this.avatarUrl,
      universityId: universityId ?? this.universityId,
      universityName: universityName ?? this.universityName,
      mustChangePassword: mustChangePassword ?? this.mustChangePassword,
      isActive: isActive ?? this.isActive,
      tempExpiresAt: tempExpiresAt ?? this.tempExpiresAt,
      orgName: orgName ?? this.orgName,
      assignedBusId: assignedBusId ?? this.assignedBusId,
      boardingStopId: boardingStopId ?? this.boardingStopId,
      driverLoginId: driverLoginId ?? this.driverLoginId,
      driverCredentialsLocked:
          driverCredentialsLocked ?? this.driverCredentialsLocked,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'id': id,
        'email': email,
        if (phone != null) 'phone': phone,
        'full_name': fullName,
        'role': role.toDbString(),
        'avatar_url': avatarUrl,
        'university_id': universityId,
        'org_id': universityId,
        'university_name': universityName,
        'must_change_password': mustChangePassword,
        'is_active': isActive,
        if (tempExpiresAt != null)
          'temp_expires_at': tempExpiresAt!.toIso8601String(),
        if (orgName != null) 'org_name': orgName,
        if (assignedBusId != null) 'assigned_bus_id': assignedBusId,
        if (boardingStopId != null) 'boarding_stop_id': boardingStopId,
        if (driverLoginId != null) 'driver_login_id': driverLoginId,
        'driver_credentials_locked': driverCredentialsLocked,
      };

  factory AppUser.fromJson(Map<String, dynamic> json) {
    final roleStr = (json['role'] as String?)?.toLowerCase() ?? 'student';
    String uniName =
        (json['university_name'] ??
                json['universityName'] ??
                json['org_name'] ??
                '')
            .toString();
    if (uniName.isEmpty && json['organizations'] is Map) {
      uniName = ((json['organizations'] as Map)['name'] ?? '').toString();
    }
    if (uniName.isEmpty && json['universities'] is Map) {
      uniName = ((json['universities'] as Map)['name'] ?? '').toString();
    }
    if (uniName.isEmpty) {
      uniName = 'COMSATS University Islamabad, Wah Campus';
    }
    final tempExpRaw = json['temp_expires_at'] ?? json['tempExpiresAt'];
    final orgIdRaw = json['org_id'] ??
        json['university_id'] ??
        json['universityId'] ??
        '11111111-1111-4111-8111-111111111111';
    return AppUser(
      id: (json['id'] ?? '').toString(),
      email: (json['email'] ?? '').toString(),
      phone: json['phone'] as String?,
      fullName: (json['full_name'] ?? json['fullName'] ?? 'UniBus User')
          .toString(),
      role: UserRole.fromDbString(roleStr),
      avatarUrl: json['avatar_url'] as String? ?? json['avatarUrl'] as String?,
      universityId: orgIdRaw.toString(),
      universityName: uniName,
      mustChangePassword: (json['must_change_password'] ??
              json['mustChangePassword'] ??
              false) ==
          true,
      isActive: (json['is_active'] ?? json['isActive'] ?? true) != false,
      tempExpiresAt: tempExpRaw != null
          ? DateTime.tryParse(tempExpRaw.toString())
          : null,
      orgName: (json['org_name'] ?? json['orgName']) as String?,
      assignedBusId: (json['assigned_bus_id'] ?? json['bus_id']) as String?,
      boardingStopId:
          (json['boarding_stop_id'] ?? json['boardingStopId']) as String?,
      driverLoginId:
          (json['driver_login_id'] ?? json['login_id']) as String?,
      driverCredentialsLocked:
          (json['driver_credentials_locked'] ?? false) == true,
    );
  }
}

class Section {
  final String id;
  final String name;
  final String? description;
  final String? icon;
  final int sortOrder;
  final int locationCount;
  final String universityId;

  const Section({
    required this.id,
    required this.name,
    this.description,
    this.icon,
    this.sortOrder = 0,
    this.locationCount = 0,
    this.universityId = 'uni-fast-isb',
  });

  Section copyWith({
    String? id,
    String? name,
    String? description,
    String? icon,
    int? sortOrder,
    int? locationCount,
    String? universityId,
  }) {
    return Section(
      id: id ?? this.id,
      name: name ?? this.name,
      description: description ?? this.description,
      icon: icon ?? this.icon,
      sortOrder: sortOrder ?? this.sortOrder,
      locationCount: locationCount ?? this.locationCount,
      universityId: universityId ?? this.universityId,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'id': id,
        'name': name,
        'description': description,
        'icon': icon,
        'sort_order': sortOrder,
        'location_count': locationCount,
        'university_id': universityId,
      };

  factory Section.fromJson(
    Map<String, dynamic> json, {
    int? locationCountOverride,
  }) {
    return Section(
      id: (json['id'] ?? '').toString(),
      name: (json['name'] ?? '').toString(),
      description: json['description'] as String?,
      icon: json['icon'] as String?,
      sortOrder: (json['sort_order'] as num?)?.toInt() ??
          (json['sortOrder'] as num?)?.toInt() ??
          0,
      locationCount: locationCountOverride ??
          (json['location_count'] as num?)?.toInt() ??
          (json['locationCount'] as num?)?.toInt() ??
          0,
      universityId:
          (json['university_id'] ?? json['universityId'] ?? 'uni-fast-isb')
              .toString(),
    );
  }
}

class Location {
  final String id;
  final String sectionId;
  final String sectionName;
  final String name;
  final String? building;
  final String? floor;
  final String? roomNumber;
  final String? description;
  final String? imageUrl;
  final List<String> keywords;
  final double lat;
  final double lng;
  final bool hasRoute;
  final String universityId;

  // Backward-compatible additions for "Capture Location"
  final double? accuracyM;
  final String?
      captureSource; // 'gps' | 'maps_link' | 'coordinates' | 'map_pin' | 'plus_code' | 'import'
  final DateTime? capturedAt;

  const Location({
    required this.id,
    required this.sectionId,
    required this.sectionName,
    required this.name,
    this.building,
    this.floor,
    this.roomNumber,
    this.description,
    this.imageUrl,
    this.keywords = const <String>[],
    required this.lat,
    required this.lng,
    this.hasRoute = false,
    this.universityId = 'uni-fast-isb',
    this.accuracyM,
    this.captureSource,
    this.capturedAt,
  });

  LatLng get latLng => LatLng(lat, lng);

  bool get verifiedOnSite =>
      captureSource == 'gps' && (accuracyM ?? 999.0) <= kGoodAccuracyM;

  Location copyWith({
    String? id,
    String? sectionId,
    String? sectionName,
    String? name,
    String? building,
    String? floor,
    String? roomNumber,
    String? description,
    String? imageUrl,
    List<String>? keywords,
    double? lat,
    double? lng,
    bool? hasRoute,
    String? universityId,
    double? accuracyM,
    String? captureSource,
    DateTime? capturedAt,
  }) {
    return Location(
      id: id ?? this.id,
      sectionId: sectionId ?? this.sectionId,
      sectionName: sectionName ?? this.sectionName,
      name: name ?? this.name,
      building: building ?? this.building,
      floor: floor ?? this.floor,
      roomNumber: roomNumber ?? this.roomNumber,
      description: description ?? this.description,
      imageUrl: imageUrl ?? this.imageUrl,
      keywords: keywords ?? this.keywords,
      lat: lat ?? this.lat,
      lng: lng ?? this.lng,
      hasRoute: hasRoute ?? this.hasRoute,
      universityId: universityId ?? this.universityId,
      accuracyM: accuracyM ?? this.accuracyM,
      captureSource: captureSource ?? this.captureSource,
      capturedAt: capturedAt ?? this.capturedAt,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'id': id,
        'section_id': sectionId,
        'section_name': sectionName,
        'name': name,
        'building': building,
        'floor': floor,
        'room_number': roomNumber,
        'description': description,
        'image_url': imageUrl,
        'keywords': keywords,
        'lat': lat,
        'lng': lng,
        'has_route': hasRoute,
        'university_id': universityId,
        'accuracy_m': accuracyM,
        'capture_source': captureSource,
        'captured_at': capturedAt?.toIso8601String(),
      };

  factory Location.fromJson(
    Map<String, dynamic> json, {
    String? sectionNameOverride,
    bool? hasRouteOverride,
  }) {
    final rawKeywords = json['keywords'];
    final parsedKeywords = rawKeywords is List
        ? rawKeywords.map((e) => e.toString()).toList()
        : <String>[];

    String secName = sectionNameOverride ??
        (json['section_name'] as String?) ??
        (json['sectionName'] as String?) ??
        '';
    if (secName.isEmpty && json['sections'] is Map) {
      secName = ((json['sections'] as Map)['name'] ?? '').toString();
    }

    bool routeFlag = hasRouteOverride ??
        (json['has_route'] as bool?) ??
        (json['hasRoute'] as bool?) ??
        false;
    if (!routeFlag && json['routes'] != null) {
      if (json['routes'] is List) {
        routeFlag = (json['routes'] as List).isNotEmpty;
      } else if (json['routes'] is Map) {
        routeFlag = (json['routes'] as Map).isNotEmpty;
      }
    }

    final rawCapAt = json['captured_at'] ?? json['capturedAt'];

    return Location(
      id: (json['id'] ?? '').toString(),
      sectionId: (json['section_id'] ?? json['sectionId'] ?? '').toString(),
      sectionName: secName,
      name: (json['name'] ?? '').toString(),
      building: json['building'] as String?,
      floor: json['floor'] as String?,
      roomNumber:
          json['room_number'] as String? ?? json['roomNumber'] as String?,
      description: json['description'] as String?,
      imageUrl: json['image_url'] as String? ?? json['imageUrl'] as String?,
      keywords: parsedKeywords,
      lat: (json['lat'] as num?)?.toDouble() ?? 0.0,
      lng: (json['lng'] as num?)?.toDouble() ?? 0.0,
      hasRoute: routeFlag,
      universityId:
          (json['university_id'] ?? json['universityId'] ?? 'uni-fast-isb')
              .toString(),
      accuracyM: (json['accuracy_m'] as num?)?.toDouble() ??
          (json['accuracyM'] as num?)?.toDouble(),
      captureSource: json['capture_source'] as String? ??
          json['captureSource'] as String?,
      capturedAt:
          rawCapAt != null ? DateTime.tryParse(rawCapAt.toString()) : null,
    );
  }
}

class Waypoint {
  final double lat;
  final double lng;
  final String? instruction;

  const Waypoint({
    required this.lat,
    required this.lng,
    this.instruction,
  });

  LatLng get latLng => LatLng(lat, lng);

  Waypoint copyWith({
    double? lat,
    double? lng,
    String? instruction,
  }) {
    return Waypoint(
      lat: lat ?? this.lat,
      lng: lng ?? this.lng,
      instruction: instruction ?? this.instruction,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'lat': lat,
        'lng': lng,
        if (instruction != null && instruction!.trim().isNotEmpty)
          'instruction': instruction!.trim(),
      };

  factory Waypoint.fromJson(Map<String, dynamic> json) {
    return Waypoint(
      lat: (json['lat'] as num?)?.toDouble() ?? 0.0,
      lng: (json['lng'] as num?)?.toDouble() ?? 0.0,
      instruction: json['instruction'] as String?,
    );
  }
}

class RouteInfo {
  final String id;
  final String locationId;
  final String originLabel;
  final List<Waypoint> waypoints;
  final double distanceMeters;
  final String method; // 'gps' | 'manual'
  final String universityId;

  const RouteInfo({
    required this.id,
    required this.locationId,
    required this.originLabel,
    required this.waypoints,
    required this.distanceMeters,
    this.method = 'manual',
    this.universityId = 'uni-fast-isb',
  });

  RouteInfo copyWith({
    String? id,
    String? locationId,
    String? originLabel,
    List<Waypoint>? waypoints,
    double? distanceMeters,
    String? method,
    String? universityId,
  }) {
    return RouteInfo(
      id: id ?? this.id,
      locationId: locationId ?? this.locationId,
      originLabel: originLabel ?? this.originLabel,
      waypoints: waypoints ?? this.waypoints,
      distanceMeters: distanceMeters ?? this.distanceMeters,
      method: method ?? this.method,
      universityId: universityId ?? this.universityId,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'id': id,
        'location_id': locationId,
        'origin_label': originLabel,
        'waypoints': waypoints.map((w) => w.toJson()).toList(),
        'distance_m': distanceMeters,
        'method': method,
        'university_id': universityId,
      };

  factory RouteInfo.fromJson(Map<String, dynamic> json) {
    final rawWps = json['waypoints'];
    final parsedWps = rawWps is List
        ? rawWps
            .whereType<Map>()
            .map((w) => Waypoint.fromJson(Map<String, dynamic>.from(w)))
            .toList()
        : <Waypoint>[];

    return RouteInfo(
      id: (json['id'] ?? '').toString(),
      locationId: (json['location_id'] ?? json['locationId'] ?? '').toString(),
      originLabel:
          (json['origin_label'] ?? json['originLabel'] ?? 'Main Campus Gate')
              .toString(),
      waypoints: parsedWps,
      distanceMeters: (json['distance_m'] as num?)?.toDouble() ??
          (json['distanceMeters'] as num?)?.toDouble() ??
          0.0,
      method: (json['method'] ?? 'manual').toString(),
      universityId:
          (json['university_id'] ?? json['universityId'] ?? 'uni-fast-isb')
              .toString(),
    );
  }
}

class NavStep {
  final String text;
  final double distanceMeters;
  final String
      maneuver; // start,straight,slight_left,left,sharp_left,slight_right,right,sharp_right,arrive
  final LatLng at;

  const NavStep({
    required this.text,
    required this.distanceMeters,
    required this.maneuver,
    required this.at,
  });
}

enum NavStatus { idle, locating, active, rerouting, arrived, error }

class NavState {
  final NavStatus status;
  final LatLng? userPosition;
  final List<LatLng> path;
  final List<LatLng> connector;
  final List<NavStep> steps;
  final int currentStepIndex;
  final double remainingMeters;
  final int etaSeconds;
  final bool offRoute;
  final bool simulated;
  final String? message;

  const NavState({
    this.status = NavStatus.idle,
    this.userPosition,
    this.path = const <LatLng>[],
    this.connector = const <LatLng>[],
    this.steps = const <NavStep>[],
    this.currentStepIndex = 0,
    this.remainingMeters = 0.0,
    this.etaSeconds = 0,
    this.offRoute = false,
    this.simulated = false,
    this.message,
  });

  NavStep? get currentStep =>
      (currentStepIndex >= 0 && currentStepIndex < steps.length)
          ? steps[currentStepIndex]
          : null;

  NavState copyWith({
    NavStatus? status,
    LatLng? userPosition,
    List<LatLng>? path,
    List<LatLng>? connector,
    List<NavStep>? steps,
    int? currentStepIndex,
    double? remainingMeters,
    int? etaSeconds,
    bool? offRoute,
    bool? simulated,
    String? message,
    bool clearMessage = false,
  }) {
    return NavState(
      status: status ?? this.status,
      userPosition: userPosition ?? this.userPosition,
      path: path ?? this.path,
      connector: connector ?? this.connector,
      steps: steps ?? this.steps,
      currentStepIndex: currentStepIndex ?? this.currentStepIndex,
      remainingMeters: remainingMeters ?? this.remainingMeters,
      etaSeconds: etaSeconds ?? this.etaSeconds,
      offRoute: offRoute ?? this.offRoute,
      simulated: simulated ?? this.simulated,
      message: clearMessage ? null : (message ?? this.message),
    );
  }
}

sealed class StartPoint {
  const StartPoint();

  const factory StartPoint.current() = CurrentStartPoint;
  const factory StartPoint.atLocation(Location location) = LocationStartPoint;
  const factory StartPoint.atPoint(LatLng point) = PointStartPoint;
}

final class CurrentStartPoint extends StartPoint {
  const CurrentStartPoint();
}

final class LocationStartPoint extends StartPoint {
  final Location location;
  const LocationStartPoint(this.location);
}

final class PointStartPoint extends StartPoint {
  final LatLng point;
  const PointStartPoint(this.point);
}

class ChatMessage {
  final String id;
  final bool fromBot;
  final String text;
  final List<String> sources;
  final bool suggestEscalation;
  final bool pending;
  final DateTime createdAt;

  const ChatMessage({
    required this.id,
    required this.fromBot,
    required this.text,
    this.sources = const <String>[],
    this.suggestEscalation = false,
    this.pending = false,
    required this.createdAt,
  });

  ChatMessage copyWith({
    String? id,
    bool? fromBot,
    String? text,
    List<String>? sources,
    bool? suggestEscalation,
    bool? pending,
    DateTime? createdAt,
  }) {
    return ChatMessage(
      id: id ?? this.id,
      fromBot: fromBot ?? this.fromBot,
      text: text ?? this.text,
      sources: sources ?? this.sources,
      suggestEscalation: suggestEscalation ?? this.suggestEscalation,
      pending: pending ?? this.pending,
      createdAt: createdAt ?? this.createdAt,
    );
  }
}

enum ThreadStatus { open, resolved }

class SupportThread {
  final String id;
  final String userId;
  final String userName;
  final String subject;
  final ThreadStatus status;
  final DateTime lastMessageAt;
  final int unreadCount;
  final String? lastPreview;
  final String universityId;

  const SupportThread({
    required this.id,
    required this.userId,
    required this.userName,
    required this.subject,
    this.status = ThreadStatus.open,
    required this.lastMessageAt,
    this.unreadCount = 0,
    this.lastPreview,
    this.universityId = 'uni-fast-isb',
  });

  SupportThread copyWith({
    String? id,
    String? userId,
    String? userName,
    String? subject,
    ThreadStatus? status,
    DateTime? lastMessageAt,
    int? unreadCount,
    String? lastPreview,
    String? universityId,
  }) {
    return SupportThread(
      id: id ?? this.id,
      userId: userId ?? this.userId,
      userName: userName ?? this.userName,
      subject: subject ?? this.subject,
      status: status ?? this.status,
      lastMessageAt: lastMessageAt ?? this.lastMessageAt,
      unreadCount: unreadCount ?? this.unreadCount,
      lastPreview: lastPreview ?? this.lastPreview,
      universityId: universityId ?? this.universityId,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'id': id,
        'user_id': userId,
        'user_name': userName,
        'subject': subject,
        'status': status == ThreadStatus.resolved ? 'resolved' : 'open',
        'last_message_at': lastMessageAt.toIso8601String(),
        'unread_count': unreadCount,
        'last_preview': lastPreview,
        'university_id': universityId,
      };

  factory SupportThread.fromJson(
    Map<String, dynamic> json, {
    int? unreadCountOverride,
    String? lastPreviewOverride,
  }) {
    final statusStr = (json['status'] as String?)?.toLowerCase() ?? 'open';
    return SupportThread(
      id: (json['id'] ?? '').toString(),
      userId: (json['user_id'] ?? json['userId'] ?? '').toString(),
      userName: (json['user_name'] ?? json['userName'] ?? 'Student').toString(),
      subject: (json['subject'] ?? '').toString(),
      status:
          statusStr == 'resolved' ? ThreadStatus.resolved : ThreadStatus.open,
      lastMessageAt: DateTime.tryParse(
                (json['last_message_at'] ?? json['lastMessageAt'] ?? '')
                    .toString(),
              ) ??
          DateTime.now(),
      unreadCount: unreadCountOverride ??
          (json['unread_count'] as num?)?.toInt() ??
          (json['unreadCount'] as num?)?.toInt() ??
          0,
      lastPreview: lastPreviewOverride ??
          (json['last_preview'] as String?) ??
          (json['lastPreview'] as String?),
      universityId:
          (json['university_id'] ?? json['universityId'] ?? 'uni-fast-isb')
              .toString(),
    );
  }
}

class SupportMessage {
  final String id;
  final String threadId;
  final String senderId;
  final bool fromAdmin;
  final bool read;
  final bool failed;
  final String body;
  final DateTime createdAt;

  const SupportMessage({
    required this.id,
    required this.threadId,
    required this.senderId,
    required this.fromAdmin,
    this.read = false,
    this.failed = false,
    required this.body,
    required this.createdAt,
  });

  SupportMessage copyWith({
    String? id,
    String? threadId,
    String? senderId,
    bool? fromAdmin,
    bool? read,
    bool? failed,
    String? body,
    DateTime? createdAt,
  }) {
    return SupportMessage(
      id: id ?? this.id,
      threadId: threadId ?? this.threadId,
      senderId: senderId ?? this.senderId,
      fromAdmin: fromAdmin ?? this.fromAdmin,
      read: read ?? this.read,
      failed: failed ?? this.failed,
      body: body ?? this.body,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'id': id,
        'thread_id': threadId,
        'sender_id': senderId,
        'sender_role': fromAdmin ? 'admin' : 'user',
        'read_at': read ? createdAt.toIso8601String() : null,
        'body': body,
        'created_at': createdAt.toIso8601String(),
      };

  factory SupportMessage.fromJson(Map<String, dynamic> json) {
    final senderRole =
        (json['sender_role'] as String?)?.toLowerCase() ?? 'user';
    final fromAdminVal =
        (json['from_admin'] as bool?) ?? (senderRole == 'admin');
    final readVal = (json['read'] as bool?) ?? (json['read_at'] != null);
    return SupportMessage(
      id: (json['id'] ?? '').toString(),
      threadId: (json['thread_id'] ?? json['threadId'] ?? '').toString(),
      senderId: (json['sender_id'] ?? json['senderId'] ?? '').toString(),
      fromAdmin: fromAdminVal,
      read: readVal,
      failed: (json['failed'] as bool?) ?? false,
      body: (json['body'] ?? '').toString(),
      createdAt: DateTime.tryParse(
                (json['created_at'] ?? json['createdAt'] ?? '').toString(),
              ) ??
          DateTime.now(),
    );
  }
}


// =============================================================================
// UNIBUS DOMAIN MODELS (Organizations, Buses, Drivers, Students, Routes, Trips)
// =============================================================================

class Organization {
  final String id;
  final String name;
  final String slug;
  final String city;
  final String? joinCode;
  final bool isActive;
  final double centerLat;
  final double centerLng;

  const Organization({
    required this.id,
    required this.name,
    required this.slug,
    required this.city,
    this.joinCode,
    this.isActive = true,
    this.centerLat = 33.7836,
    this.centerLng = 72.7231,
  });

  LatLng get center => LatLng(centerLat, centerLng);

  Organization copyWith({
    String? id,
    String? name,
    String? slug,
    String? city,
    String? joinCode,
    bool? isActive,
    double? centerLat,
    double? centerLng,
  }) {
    return Organization(
      id: id ?? this.id,
      name: name ?? this.name,
      slug: slug ?? this.slug,
      city: city ?? this.city,
      joinCode: joinCode ?? this.joinCode,
      isActive: isActive ?? this.isActive,
      centerLat: centerLat ?? this.centerLat,
      centerLng: centerLng ?? this.centerLng,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'id': id,
        'name': name,
        'slug': slug,
        'city': city,
        if (joinCode != null) 'join_code': joinCode,
        'is_active': isActive,
        'center_lat': centerLat,
        'center_lng': centerLng,
      };

  factory Organization.fromJson(Map<String, dynamic> json) {
    final cityStr = (json['city'] ?? 'Wah Cantt').toString();
    final isIsb = cityStr.toLowerCase().contains('islamabad');
    return Organization(
      id: (json['id'] ?? '').toString(),
      name: (json['name'] ?? '').toString(),
      slug: (json['slug'] ?? '').toString(),
      city: cityStr,
      joinCode: (json['join_code'] ?? json['joinCode']) as String?,
      isActive: (json['is_active'] ?? json['isActive'] ?? true) != false,
      centerLat: (json['center_lat'] as num?)?.toDouble() ??
          (isIsb ? 33.6565 : 33.7836),
      centerLng: (json['center_lng'] as num?)?.toDouble() ??
          (isIsb ? 73.0155 : 72.7231),
    );
  }
}

class DriverProfile {
  final String profileId;
  final String orgId;
  final String fullName;
  final String loginId;
  final String contactPhone;
  final String? licenseNo;
  final String? photoUrl;
  final bool isActive;
  final bool credentialsLocked;
  final DateTime? lastLoginAt;
  final String? assignedBusId;
  final String? assignedBusNumber;

  const DriverProfile({
    required this.profileId,
    required this.orgId,
    required this.fullName,
    required this.loginId,
    required this.contactPhone,
    this.licenseNo,
    this.photoUrl,
    this.isActive = true,
    this.credentialsLocked = false,
    this.lastLoginAt,
    this.assignedBusId,
    this.assignedBusNumber,
  });

  DriverProfile copyWith({
    String? profileId,
    String? orgId,
    String? fullName,
    String? loginId,
    String? contactPhone,
    String? licenseNo,
    String? photoUrl,
    bool? isActive,
    bool? credentialsLocked,
    DateTime? lastLoginAt,
    String? assignedBusId,
    String? assignedBusNumber,
    bool clearAssignedBus = false,
  }) {
    return DriverProfile(
      profileId: profileId ?? this.profileId,
      orgId: orgId ?? this.orgId,
      fullName: fullName ?? this.fullName,
      loginId: loginId ?? this.loginId,
      contactPhone: contactPhone ?? this.contactPhone,
      licenseNo: licenseNo ?? this.licenseNo,
      photoUrl: photoUrl ?? this.photoUrl,
      isActive: isActive ?? this.isActive,
      credentialsLocked: credentialsLocked ?? this.credentialsLocked,
      lastLoginAt: lastLoginAt ?? this.lastLoginAt,
      assignedBusId:
          clearAssignedBus ? null : (assignedBusId ?? this.assignedBusId),
      assignedBusNumber: clearAssignedBus
          ? null
          : (assignedBusNumber ?? this.assignedBusNumber),
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'profile_id': profileId,
        'org_id': orgId,
        'full_name': fullName,
        'login_id': loginId,
        'contact_phone': contactPhone,
        'license_no': licenseNo,
        'photo_url': photoUrl,
        'is_active': isActive,
        'credentials_locked': credentialsLocked,
        if (lastLoginAt != null)
          'last_login_at': lastLoginAt!.toIso8601String(),
        if (assignedBusId != null) 'assigned_bus_id': assignedBusId,
        if (assignedBusNumber != null) 'assigned_bus_number': assignedBusNumber,
      };

  factory DriverProfile.fromJson(Map<String, dynamic> json) {
    String nameStr =
        (json['full_name'] ?? json['fullName'] ?? '').toString();
    if (nameStr.isEmpty && json['profiles'] is Map) {
      nameStr = ((json['profiles'] as Map)['full_name'] ?? '').toString();
    }
    if (nameStr.isEmpty) {
      nameStr = (json['login_id'] ?? 'Driver').toString();
    }
    return DriverProfile(
      profileId:
          (json['profile_id'] ?? json['profileId'] ?? json['id'] ?? '')
              .toString(),
      orgId: (json['org_id'] ?? json['orgId'] ?? '').toString(),
      fullName: nameStr,
      loginId: (json['login_id'] ?? json['loginId'] ?? '').toString(),
      contactPhone:
          (json['contact_phone'] ?? json['contactPhone'] ?? '+923001234567')
              .toString(),
      licenseNo: (json['license_no'] ?? json['licenseNo']) as String?,
      photoUrl: (json['photo_url'] ?? json['photoUrl']) as String?,
      isActive: (json['is_active'] ?? json['isActive'] ?? true) != false,
      credentialsLocked:
          (json['credentials_locked'] ?? json['credentialsLocked'] ?? false) ==
              true,
      lastLoginAt: json['last_login_at'] != null
          ? DateTime.tryParse(json['last_login_at'].toString())
          : null,
      assignedBusId:
          (json['assigned_bus_id'] ?? json['assignedBusId']) as String?,
      assignedBusNumber:
          (json['assigned_bus_number'] ?? json['assignedBusNumber']) as String?,
    );
  }
}

class StudentProfile {
  final String profileId;
  final String orgId;
  final String fullName;
  final String phone;
  final String? busId;
  final String? busNumber;
  final String? boardingStopId;
  final String? boardingStopName;
  final String status; // 'active' | 'pending' | 'removed'
  final DateTime? busChangedAt;

  const StudentProfile({
    required this.profileId,
    required this.orgId,
    required this.fullName,
    required this.phone,
    this.busId,
    this.busNumber,
    this.boardingStopId,
    this.boardingStopName,
    this.status = 'active',
    this.busChangedAt,
  });

  bool get canSelfChangeBus {
    if (busChangedAt == null) return true;
    return DateTime.now().difference(busChangedAt!).inDays >=
        kStudentBusChangeCooldownDays;
  }

  int get cooldownDaysRemaining {
    if (busChangedAt == null) return 0;
    final elapsed = DateTime.now().difference(busChangedAt!).inDays;
    final rem = kStudentBusChangeCooldownDays - elapsed;
    return rem > 0 ? rem : 0;
  }

  StudentProfile copyWith({
    String? profileId,
    String? orgId,
    String? fullName,
    String? phone,
    String? busId,
    String? busNumber,
    String? boardingStopId,
    String? boardingStopName,
    String? status,
    DateTime? busChangedAt,
  }) {
    return StudentProfile(
      profileId: profileId ?? this.profileId,
      orgId: orgId ?? this.orgId,
      fullName: fullName ?? this.fullName,
      phone: phone ?? this.phone,
      busId: busId ?? this.busId,
      busNumber: busNumber ?? this.busNumber,
      boardingStopId: boardingStopId ?? this.boardingStopId,
      boardingStopName: boardingStopName ?? this.boardingStopName,
      status: status ?? this.status,
      busChangedAt: busChangedAt ?? this.busChangedAt,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'profile_id': profileId,
        'org_id': orgId,
        'full_name': fullName,
        'phone': phone,
        'bus_id': busId,
        'bus_number': busNumber,
        'boarding_stop_id': boardingStopId,
        'boarding_stop_name': boardingStopName,
        'status': status,
        if (busChangedAt != null)
          'bus_changed_at': busChangedAt!.toIso8601String(),
      };

  factory StudentProfile.fromJson(Map<String, dynamic> json) {
    String nameStr =
        (json['full_name'] ?? json['fullName'] ?? '').toString();
    String phoneStr = (json['phone'] ?? '').toString();
    if (json['profiles'] is Map) {
      final p = json['profiles'] as Map;
      if (nameStr.isEmpty) nameStr = (p['full_name'] ?? '').toString();
      if (phoneStr.isEmpty) phoneStr = (p['phone'] ?? '').toString();
    }
    return StudentProfile(
      profileId:
          (json['profile_id'] ?? json['profileId'] ?? json['id'] ?? '')
              .toString(),
      orgId: (json['org_id'] ?? json['orgId'] ?? '').toString(),
      fullName: nameStr.isEmpty ? 'Student' : nameStr,
      phone: phoneStr.isEmpty ? '+923000000000' : phoneStr,
      busId: (json['bus_id'] ?? json['busId']) as String?,
      busNumber: (json['bus_number'] ?? json['busNumber']) as String?,
      boardingStopId:
          (json['boarding_stop_id'] ?? json['boardingStopId']) as String?,
      boardingStopName:
          (json['boarding_stop_name'] ?? json['boardingStopName']) as String?,
      status: (json['status'] ?? 'active').toString(),
      busChangedAt: json['bus_changed_at'] != null
          ? DateTime.tryParse(json['bus_changed_at'].toString())
          : null,
    );
  }
}

class RouteStop {
  final String id;
  final String orgId;
  final String routeId;
  final String name;
  final double lat;
  final double lng;
  final int seq;
  final int offsetMin;
  final int? inboundOffsetMin;
  final int dwellSec;
  final bool isTerminal;

  const RouteStop({
    required this.id,
    required this.orgId,
    required this.routeId,
    required this.name,
    required this.lat,
    required this.lng,
    required this.seq,
    this.offsetMin = 0,
    this.inboundOffsetMin,
    this.dwellSec = kDefaultStopDwellSec,
    this.isTerminal = false,
  });

  LatLng get latLng => LatLng(lat, lng);
  GeoPoint get geoPoint => GeoPoint(lat, lng);

  EtaStopInput toEtaInput() => EtaStopInput(
        id: id,
        name: name,
        point: geoPoint,
        seq: seq,
        offsetMin: offsetMin,
        inboundOffsetMin: inboundOffsetMin,
        dwellSec: dwellSec,
        isTerminal: isTerminal,
      );

  RouteStop copyWith({
    String? id,
    String? orgId,
    String? routeId,
    String? name,
    double? lat,
    double? lng,
    int? seq,
    int? offsetMin,
    int? inboundOffsetMin,
    int? dwellSec,
    bool? isTerminal,
  }) {
    return RouteStop(
      id: id ?? this.id,
      orgId: orgId ?? this.orgId,
      routeId: routeId ?? this.routeId,
      name: name ?? this.name,
      lat: lat ?? this.lat,
      lng: lng ?? this.lng,
      seq: seq ?? this.seq,
      offsetMin: offsetMin ?? this.offsetMin,
      inboundOffsetMin: inboundOffsetMin ?? this.inboundOffsetMin,
      dwellSec: dwellSec ?? this.dwellSec,
      isTerminal: isTerminal ?? this.isTerminal,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'id': id,
        'org_id': orgId,
        'route_id': routeId,
        'name': name,
        'lat': lat,
        'lng': lng,
        'seq': seq,
        'offset_min': offsetMin,
        if (inboundOffsetMin != null) 'inbound_offset_min': inboundOffsetMin,
        'dwell_sec': dwellSec,
        'is_terminal': isTerminal,
      };

  factory RouteStop.fromJson(Map<String, dynamic> json) {
    return RouteStop(
      id: (json['id'] ?? '').toString(),
      orgId: (json['org_id'] ?? json['orgId'] ?? '').toString(),
      routeId: (json['route_id'] ?? json['routeId'] ?? '').toString(),
      name: (json['name'] ?? '').toString(),
      lat: (json['lat'] as num?)?.toDouble() ?? 33.7836,
      lng: (json['lng'] as num?)?.toDouble() ?? 72.7231,
      seq: (json['seq'] as num?)?.toInt() ?? 1,
      offsetMin: (json['offset_min'] as num?)?.toInt() ??
          (json['offsetMin'] as num?)?.toInt() ??
          0,
      inboundOffsetMin: (json['inbound_offset_min'] as num?)?.toInt() ??
          (json['inboundOffsetMin'] as num?)?.toInt(),
      dwellSec: (json['dwell_sec'] as num?)?.toInt() ??
          (json['dwellSec'] as num?)?.toInt() ??
          kDefaultStopDwellSec,
      isTerminal:
          (json['is_terminal'] ?? json['isTerminal'] ?? false) == true,
    );
  }
}

class BusRoute {
  final String id;
  final String orgId;
  final String busId;
  final String name;
  final List<LatLng> geometryOutbound;
  final List<LatLng> geometryInbound;
  final String geometrySource; // 'recorded' | 'routed' | 'straight'
  final List<RouteStop> stops;

  const BusRoute({
    required this.id,
    required this.orgId,
    required this.busId,
    required this.name,
    this.geometryOutbound = const <LatLng>[],
    this.geometryInbound = const <LatLng>[],
    this.geometrySource = 'routed',
    this.stops = const <RouteStop>[],
  });

  List<LatLng> polylineForDirection(String direction) {
    if (direction.toLowerCase() == 'inbound') {
      if (geometryInbound.length >= 2) return geometryInbound;
      if (geometryOutbound.length >= 2) {
        return geometryOutbound.reversed.toList();
      }
      final sorted = List<RouteStop>.from(stops)
        ..sort((a, b) => b.seq.compareTo(a.seq));
      return sorted.map((s) => s.latLng).toList();
    }
    if (geometryOutbound.length >= 2) return geometryOutbound;
    final sorted = List<RouteStop>.from(stops)
      ..sort((a, b) => a.seq.compareTo(b.seq));
    return sorted.map((s) => s.latLng).toList();
  }

  BusRoute copyWith({
    String? id,
    String? orgId,
    String? busId,
    String? name,
    List<LatLng>? geometryOutbound,
    List<LatLng>? geometryInbound,
    String? geometrySource,
    List<RouteStop>? stops,
  }) {
    return BusRoute(
      id: id ?? this.id,
      orgId: orgId ?? this.orgId,
      busId: busId ?? this.busId,
      name: name ?? this.name,
      geometryOutbound: geometryOutbound ?? this.geometryOutbound,
      geometryInbound: geometryInbound ?? this.geometryInbound,
      geometrySource: geometrySource ?? this.geometrySource,
      stops: stops ?? this.stops,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'id': id,
        'org_id': orgId,
        'bus_id': busId,
        'name': name,
        'geometry_outbound':
            geometryOutbound.map((p) => [p.latitude, p.longitude]).toList(),
        'geometry_inbound':
            geometryInbound.map((p) => [p.latitude, p.longitude]).toList(),
        'geometry_source': geometrySource,
        'stops': stops.map((s) => s.toJson()).toList(),
      };

  static List<LatLng> _parseGeometry(dynamic raw) {
    if (raw is! List) return const <LatLng>[];
    final points = <LatLng>[];
    for (final item in raw) {
      if (item is List && item.length >= 2) {
        final lat = (item[0] as num?)?.toDouble();
        final lng = (item[1] as num?)?.toDouble();
        if (lat != null && lng != null) {
          points.add(LatLng(lat, lng));
        }
      } else if (item is Map) {
        final lat = (item['lat'] as num?)?.toDouble();
        final lng = (item['lng'] as num?)?.toDouble();
        if (lat != null && lng != null) {
          points.add(LatLng(lat, lng));
        }
      }
    }
    return points;
  }

  factory BusRoute.fromJson(
    Map<String, dynamic> json, {
    List<RouteStop>? stopsOverride,
  }) {
    List<RouteStop> parsedStops = stopsOverride ?? const <RouteStop>[];
    if (parsedStops.isEmpty && json['route_stops'] is List) {
      parsedStops = (json['route_stops'] as List)
          .whereType<Map>()
          .map((e) => RouteStop.fromJson(Map<String, dynamic>.from(e)))
          .toList()
        ..sort((a, b) => a.seq.compareTo(b.seq));
    } else if (parsedStops.isEmpty && json['stops'] is List) {
      parsedStops = (json['stops'] as List)
          .whereType<Map>()
          .map((e) => RouteStop.fromJson(Map<String, dynamic>.from(e)))
          .toList()
        ..sort((a, b) => a.seq.compareTo(b.seq));
    }

    return BusRoute(
      id: (json['id'] ?? '').toString(),
      orgId: (json['org_id'] ?? json['orgId'] ?? '').toString(),
      busId: (json['bus_id'] ?? json['busId'] ?? '').toString(),
      name: (json['name'] ?? '').toString(),
      geometryOutbound: _parseGeometry(
        json['geometry_outbound'] ?? json['geometryOutbound'],
      ),
      geometryInbound: _parseGeometry(
        json['geometry_inbound'] ?? json['geometryInbound'],
      ),
      geometrySource:
          (json['geometry_source'] ?? json['geometrySource'] ?? 'routed')
              .toString(),
      stops: parsedStops,
    );
  }
}

class BusSchedule {
  final String id;
  final String orgId;
  final String busId;
  final String direction; // 'outbound' | 'inbound'
  final String label;
  final String startTime; // 'HH:mm:ss' or 'HH:mm'
  final List<int> daysOfWeek;
  final bool isActive;

  const BusSchedule({
    required this.id,
    required this.orgId,
    required this.busId,
    required this.direction,
    required this.label,
    required this.startTime,
    this.daysOfWeek = const <int>[1, 2, 3, 4, 5],
    this.isActive = true,
  });

  String get formattedStartTime {
    final parts = startTime.split(':');
    if (parts.length < 2) return startTime;
    final h = int.tryParse(parts[0]) ?? 7;
    final m = int.tryParse(parts[1]) ?? 0;
    final period = h >= 12 ? 'PM' : 'AM';
    final h12 = h % 12 == 0 ? 12 : h % 12;
    final mStr = m.toString().padLeft(2, '0');
    return '$h12:$mStr $period';
  }

  BusSchedule copyWith({
    String? id,
    String? orgId,
    String? busId,
    String? direction,
    String? label,
    String? startTime,
    List<int>? daysOfWeek,
    bool? isActive,
  }) {
    return BusSchedule(
      id: id ?? this.id,
      orgId: orgId ?? this.orgId,
      busId: busId ?? this.busId,
      direction: direction ?? this.direction,
      label: label ?? this.label,
      startTime: startTime ?? this.startTime,
      daysOfWeek: daysOfWeek ?? this.daysOfWeek,
      isActive: isActive ?? this.isActive,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'id': id,
        'org_id': orgId,
        'bus_id': busId,
        'direction': direction,
        'label': label,
        'start_time': startTime,
        'days_of_week': daysOfWeek,
        'is_active': isActive,
      };

  factory BusSchedule.fromJson(Map<String, dynamic> json) {
    final rawDays = json['days_of_week'] ?? json['daysOfWeek'];
    final days = rawDays is List
        ? rawDays
            .map((e) => (e as num?)?.toInt() ?? 1)
            .toList()
        : const <int>[1, 2, 3, 4, 5];
    return BusSchedule(
      id: (json['id'] ?? '').toString(),
      orgId: (json['org_id'] ?? json['orgId'] ?? '').toString(),
      busId: (json['bus_id'] ?? json['busId'] ?? '').toString(),
      direction: (json['direction'] ?? 'outbound').toString(),
      label: (json['label'] ?? 'Morning Pick-up').toString(),
      startTime:
          (json['start_time'] ?? json['startTime'] ?? '07:15:00').toString(),
      daysOfWeek: days,
      isActive: (json['is_active'] ?? json['isActive'] ?? true) != false,
    );
  }
}

class BusPosition {
  final String busId;
  final String tripId;
  final double lat;
  final double lng;
  final double speedMps;
  final double headingDeg;
  final double accuracyM;
  final DateTime recordedAt;

  const BusPosition({
    required this.busId,
    required this.tripId,
    required this.lat,
    required this.lng,
    this.speedMps = 8.5,
    this.headingDeg = 0.0,
    this.accuracyM = 6.0,
    required this.recordedAt,
  });

  LatLng get latLng => LatLng(lat, lng);
  GeoPoint get geoPoint => GeoPoint(lat, lng);
  double get speedKmh => speedMps * 3.6;

  BusPosition copyWith({
    String? busId,
    String? tripId,
    double? lat,
    double? lng,
    double? speedMps,
    double? headingDeg,
    double? accuracyM,
    DateTime? recordedAt,
  }) {
    return BusPosition(
      busId: busId ?? this.busId,
      tripId: tripId ?? this.tripId,
      lat: lat ?? this.lat,
      lng: lng ?? this.lng,
      speedMps: speedMps ?? this.speedMps,
      headingDeg: headingDeg ?? this.headingDeg,
      accuracyM: accuracyM ?? this.accuracyM,
      recordedAt: recordedAt ?? this.recordedAt,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'bus_id': busId,
        'trip_id': tripId,
        'lat': lat,
        'lng': lng,
        'speed_mps': speedMps,
        'heading_deg': headingDeg,
        'accuracy_m': accuracyM,
        'recorded_at': recordedAt.toIso8601String(),
      };

  factory BusPosition.fromJson(Map<String, dynamic> json) {
    return BusPosition(
      busId: (json['bus_id'] ?? json['busId'] ?? '').toString(),
      tripId: (json['trip_id'] ?? json['tripId'] ?? '').toString(),
      lat: (json['lat'] as num?)?.toDouble() ?? 33.7836,
      lng: (json['lng'] as num?)?.toDouble() ?? 72.7231,
      speedMps: (json['speed_mps'] as num?)?.toDouble() ??
          (json['speedMps'] as num?)?.toDouble() ??
          0.0,
      headingDeg: (json['heading_deg'] as num?)?.toDouble() ??
          (json['headingDeg'] as num?)?.toDouble() ??
          0.0,
      accuracyM: (json['accuracy_m'] as num?)?.toDouble() ??
          (json['accuracyM'] as num?)?.toDouble() ??
          8.0,
      recordedAt: DateTime.tryParse(
                (json['recorded_at'] ?? json['recordedAt'] ?? '').toString(),
              ) ??
          DateTime.now(),
    );
  }
}

class BusTrip {
  final String id;
  final String orgId;
  final String busId;
  final String driverId;
  final String routeId;
  final String? scheduleId;
  final String direction; // 'outbound' | 'inbound'
  final String status; // 'active' | 'completed' | 'cancelled'
  final DateTime startedAt;
  final DateTime? endedAt;
  final double? lastLat;
  final double? lastLng;
  final double? lastSpeedMps;
  final double? lastHeadingDeg;
  final DateTime? lastHeartbeatAt;
  final int currentStopSeq;
  final int reportedDelayMinutes;
  final String? delayReason;
  final Set<String> arrivedStopIds;

  const BusTrip({
    required this.id,
    required this.orgId,
    required this.busId,
    required this.driverId,
    required this.routeId,
    this.scheduleId,
    this.direction = 'outbound',
    this.status = 'active',
    required this.startedAt,
    this.endedAt,
    this.lastLat,
    this.lastLng,
    this.lastSpeedMps,
    this.lastHeadingDeg,
    this.lastHeartbeatAt,
    this.currentStopSeq = 0,
    this.reportedDelayMinutes = 0,
    this.delayReason,
    this.arrivedStopIds = const <String>{},
  });

  bool get isActive => status == 'active';

  GeoPoint? get lastGeoPoint =>
      (lastLat != null && lastLng != null) ? GeoPoint(lastLat!, lastLng!) : null;

  LatLng? get lastLatLng =>
      (lastLat != null && lastLng != null) ? LatLng(lastLat!, lastLng!) : null;

  BusTrip copyWith({
    String? id,
    String? orgId,
    String? busId,
    String? driverId,
    String? routeId,
    String? scheduleId,
    String? direction,
    String? status,
    DateTime? startedAt,
    DateTime? endedAt,
    double? lastLat,
    double? lastLng,
    double? lastSpeedMps,
    double? lastHeadingDeg,
    DateTime? lastHeartbeatAt,
    int? currentStopSeq,
    int? reportedDelayMinutes,
    String? delayReason,
    Set<String>? arrivedStopIds,
  }) {
    return BusTrip(
      id: id ?? this.id,
      orgId: orgId ?? this.orgId,
      busId: busId ?? this.busId,
      driverId: driverId ?? this.driverId,
      routeId: routeId ?? this.routeId,
      scheduleId: scheduleId ?? this.scheduleId,
      direction: direction ?? this.direction,
      status: status ?? this.status,
      startedAt: startedAt ?? this.startedAt,
      endedAt: endedAt ?? this.endedAt,
      lastLat: lastLat ?? this.lastLat,
      lastLng: lastLng ?? this.lastLng,
      lastSpeedMps: lastSpeedMps ?? this.lastSpeedMps,
      lastHeadingDeg: lastHeadingDeg ?? this.lastHeadingDeg,
      lastHeartbeatAt: lastHeartbeatAt ?? this.lastHeartbeatAt,
      currentStopSeq: currentStopSeq ?? this.currentStopSeq,
      reportedDelayMinutes: reportedDelayMinutes ?? this.reportedDelayMinutes,
      delayReason: delayReason ?? this.delayReason,
      arrivedStopIds: arrivedStopIds ?? this.arrivedStopIds,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'id': id,
        'org_id': orgId,
        'bus_id': busId,
        'driver_id': driverId,
        'route_id': routeId,
        if (scheduleId != null) 'schedule_id': scheduleId,
        'direction': direction,
        'status': status,
        'started_at': startedAt.toIso8601String(),
        if (endedAt != null) 'ended_at': endedAt!.toIso8601String(),
        if (lastLat != null) 'last_lat': lastLat,
        if (lastLng != null) 'last_lng': lastLng,
        if (lastSpeedMps != null) 'last_speed_mps': lastSpeedMps,
        if (lastHeadingDeg != null) 'last_heading_deg': lastHeadingDeg,
        if (lastHeartbeatAt != null)
          'last_heartbeat_at': lastHeartbeatAt!.toIso8601String(),
        'current_stop_seq': currentStopSeq,
        'reported_delay_minutes': reportedDelayMinutes,
        if (delayReason != null) 'delay_reason': delayReason,
      };

  factory BusTrip.fromJson(Map<String, dynamic> json) {
    return BusTrip(
      id: (json['id'] ?? '').toString(),
      orgId: (json['org_id'] ?? json['orgId'] ?? '').toString(),
      busId: (json['bus_id'] ?? json['busId'] ?? '').toString(),
      driverId: (json['driver_id'] ?? json['driverId'] ?? '').toString(),
      routeId: (json['route_id'] ?? json['routeId'] ?? '').toString(),
      scheduleId: (json['schedule_id'] ?? json['scheduleId']) as String?,
      direction: (json['direction'] ?? 'outbound').toString(),
      status: (json['status'] ?? 'active').toString(),
      startedAt: DateTime.tryParse(
                (json['started_at'] ?? json['startedAt'] ?? '').toString(),
              ) ??
          DateTime.now(),
      endedAt: json['ended_at'] != null
          ? DateTime.tryParse(json['ended_at'].toString())
          : null,
      lastLat: (json['last_lat'] as num?)?.toDouble() ??
          (json['lastLat'] as num?)?.toDouble(),
      lastLng: (json['last_lng'] as num?)?.toDouble() ??
          (json['lastLng'] as num?)?.toDouble(),
      lastSpeedMps: (json['last_speed_mps'] as num?)?.toDouble() ??
          (json['lastSpeedMps'] as num?)?.toDouble(),
      lastHeadingDeg: (json['last_heading_deg'] as num?)?.toDouble() ??
          (json['lastHeadingDeg'] as num?)?.toDouble(),
      lastHeartbeatAt: json['last_heartbeat_at'] != null
          ? DateTime.tryParse(json['last_heartbeat_at'].toString())
          : null,
      currentStopSeq: (json['current_stop_seq'] as num?)?.toInt() ?? 0,
      reportedDelayMinutes:
          (json['reported_delay_minutes'] as num?)?.toInt() ?? 0,
      delayReason: json['delay_reason'] as String?,
    );
  }
}

class Bus {
  final String id;
  final String orgId;
  final String busNumber; // normalized UPPERCASE alphanumeric 1..10
  final String numberPlate;
  final int capacity;
  final String status; // 'active' | 'inactive' | 'maintenance'
  final String? assignedDriverId;
  final String? assignedDriverName;
  final String? assignedDriverPhone;
  final String? notes;

  const Bus({
    required this.id,
    required this.orgId,
    required this.busNumber,
    required this.numberPlate,
    this.capacity = 50,
    this.status = 'active',
    this.assignedDriverId,
    this.assignedDriverName,
    this.assignedDriverPhone,
    this.notes,
  });

  String get displayLabel => 'Bus $busNumber';

  Bus copyWith({
    String? id,
    String? orgId,
    String? busNumber,
    String? numberPlate,
    int? capacity,
    String? status,
    String? assignedDriverId,
    String? assignedDriverName,
    String? assignedDriverPhone,
    String? notes,
    bool clearDriver = false,
  }) {
    return Bus(
      id: id ?? this.id,
      orgId: orgId ?? this.orgId,
      busNumber: busNumber ?? this.busNumber,
      numberPlate: numberPlate ?? this.numberPlate,
      capacity: capacity ?? this.capacity,
      status: status ?? this.status,
      assignedDriverId:
          clearDriver ? null : (assignedDriverId ?? this.assignedDriverId),
      assignedDriverName:
          clearDriver ? null : (assignedDriverName ?? this.assignedDriverName),
      assignedDriverPhone:
          clearDriver ? null : (assignedDriverPhone ?? this.assignedDriverPhone),
      notes: notes ?? this.notes,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'id': id,
        'org_id': orgId,
        'bus_number': busNumber,
        'number_plate': numberPlate,
        'capacity': capacity,
        'status': status,
        'assigned_driver_id': assignedDriverId,
        'assigned_driver_name': assignedDriverName,
        'assigned_driver_phone': assignedDriverPhone,
        'notes': notes,
      };

  factory Bus.fromJson(Map<String, dynamic> json) {
    return Bus(
      id: (json['id'] ?? '').toString(),
      orgId: (json['org_id'] ?? json['orgId'] ?? '').toString(),
      busNumber: (json['bus_number'] ?? json['busNumber'] ?? '')
          .toString()
          .toUpperCase(),
      numberPlate: (json['number_plate'] ?? json['numberPlate'] ?? '')
          .toString()
          .toUpperCase(),
      capacity: (json['capacity'] as num?)?.toInt() ?? 50,
      status: (json['status'] ?? 'active').toString(),
      assignedDriverId:
          (json['assigned_driver_id'] ?? json['assignedDriverId']) as String?,
      assignedDriverName:
          (json['assigned_driver_name'] ?? json['assignedDriverName'])
              as String?,
      assignedDriverPhone:
          (json['assigned_driver_phone'] ?? json['assignedDriverPhone'])
              as String?,
      notes: json['notes'] as String?,
    );
  }
}

class AppNotification {
  final String id;
  final String orgId;
  final String? recipientId;
  final String? busId;
  final String audience; // 'admin' | 'bus_students' | 'user'
  final String kind; // 'trip_started' | 'approaching_stop' | 'arrived_stop' | 'delay' | 'trip_ended'
  final String title;
  final String body;
  final DateTime createdAt;
  final DateTime? readAt;

  const AppNotification({
    required this.id,
    required this.orgId,
    this.recipientId,
    this.busId,
    this.audience = 'bus_students',
    this.kind = 'trip_started',
    required this.title,
    required this.body,
    required this.createdAt,
    this.readAt,
  });

  bool get isRead => readAt != null;

  AppNotification copyWith({DateTime? readAt}) {
    return AppNotification(
      id: id,
      orgId: orgId,
      recipientId: recipientId,
      busId: busId,
      audience: audience,
      kind: kind,
      title: title,
      body: body,
      createdAt: createdAt,
      readAt: readAt ?? this.readAt,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'id': id,
        'org_id': orgId,
        'recipient_id': recipientId,
        'bus_id': busId,
        'audience': audience,
        'kind': kind,
        'title': title,
        'body': body,
        'created_at': createdAt.toIso8601String(),
        if (readAt != null) 'read_at': readAt!.toIso8601String(),
      };

  factory AppNotification.fromJson(Map<String, dynamic> json) {
    return AppNotification(
      id: (json['id'] ?? '').toString(),
      orgId: (json['org_id'] ?? json['orgId'] ?? '').toString(),
      recipientId:
          (json['recipient_id'] ?? json['recipientId']) as String?,
      busId: (json['bus_id'] ?? json['busId']) as String?,
      audience: (json['audience'] ?? 'bus_students').toString(),
      kind: (json['kind'] ?? 'trip_started').toString(),
      title: (json['title'] ?? '').toString(),
      body: (json['body'] ?? '').toString(),
      createdAt: DateTime.tryParse(
                (json['created_at'] ?? json['createdAt'] ?? '').toString(),
              ) ??
          DateTime.now(),
      readAt: json['read_at'] != null
          ? DateTime.tryParse(json['read_at'].toString())
          : null,
    );
  }
}
