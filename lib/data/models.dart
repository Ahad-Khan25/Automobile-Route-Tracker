import 'package:latlong2/latlong.dart';
import '../core/constants.dart';

enum LoadState { loading, ready, empty, error }

enum UserRole { user, admin }

enum AuthStatus {
  unknown,
  signedOut,
  signedIn,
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
  final String fullName;
  final UserRole role;
  final String? avatarUrl;
  final String universityId;
  final String universityName;
  final bool mustChangePassword;
  final bool isActive;
  final DateTime? tempExpiresAt;
  final String? orgName;

  const AppUser({
    required this.id,
    required this.email,
    required this.fullName,
    required this.role,
    this.avatarUrl,
    this.universityId = 'uni-fast-isb',
    this.universityName = 'FAST-NUCES Islamabad',
    this.mustChangePassword = false,
    this.isActive = true,
    this.tempExpiresAt,
    this.orgName,
  });

  bool get isAdmin => role == UserRole.admin && isActive && !mustChangePassword;

  AppUser copyWith({
    String? id,
    String? email,
    String? fullName,
    UserRole? role,
    String? avatarUrl,
    String? universityId,
    String? universityName,
    bool? mustChangePassword,
    bool? isActive,
    DateTime? tempExpiresAt,
    String? orgName,
  }) {
    return AppUser(
      id: id ?? this.id,
      email: email ?? this.email,
      fullName: fullName ?? this.fullName,
      role: role ?? this.role,
      avatarUrl: avatarUrl ?? this.avatarUrl,
      universityId: universityId ?? this.universityId,
      universityName: universityName ?? this.universityName,
      mustChangePassword: mustChangePassword ?? this.mustChangePassword,
      isActive: isActive ?? this.isActive,
      tempExpiresAt: tempExpiresAt ?? this.tempExpiresAt,
      orgName: orgName ?? this.orgName,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'id': id,
        'email': email,
        'full_name': fullName,
        'role': role == UserRole.admin ? 'admin' : 'user',
        'avatar_url': avatarUrl,
        'university_id': universityId,
        'university_name': universityName,
        'must_change_password': mustChangePassword,
        'is_active': isActive,
        if (tempExpiresAt != null)
          'temp_expires_at': tempExpiresAt!.toIso8601String(),
        if (orgName != null) 'org_name': orgName,
      };

  factory AppUser.fromJson(Map<String, dynamic> json) {
    final roleStr = (json['role'] as String?)?.toLowerCase() ?? 'user';
    String uniName =
        (json['university_name'] ??
                json['universityName'] ??
                json['org_name'] ??
                '')
            .toString();
    if (uniName.isEmpty && json['universities'] is Map) {
      uniName = ((json['universities'] as Map)['name'] ?? '').toString();
    }
    if (uniName.isEmpty) {
      uniName = 'FAST-NUCES Islamabad';
    }
    final tempExpRaw = json['temp_expires_at'] ?? json['tempExpiresAt'];
    return AppUser(
      id: (json['id'] ?? '').toString(),
      email: (json['email'] ?? '').toString(),
      fullName: (json['full_name'] ?? json['fullName'] ?? 'Campus User')
          .toString(),
      role: roleStr == 'admin' ? UserRole.admin : UserRole.user,
      avatarUrl: json['avatar_url'] as String? ?? json['avatarUrl'] as String?,
      universityId:
          (json['university_id'] ?? json['universityId'] ?? 'uni-fast-isb')
              .toString(),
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
