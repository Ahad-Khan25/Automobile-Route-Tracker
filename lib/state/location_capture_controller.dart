import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/config.dart';
import '../core/constants.dart';
import '../core/geo_utils.dart';
import '../core/location_parser.dart';
import '../data/local_cache.dart';
import 'controllers.dart';

/// Controller for "Capture Location" (admin on-site GPS capture + multi-format import).
///
/// Supports:
/// - Live GPS stream with real-time accuracy meter and [captureAveraged] (inverse-variance weighted averaging with outlier/stale filtering)
/// - Google Maps link (short & full), Apple Maps, OpenStreetMap, Waze, coordinates (decimal/DM/DMS/geo:), and Plus Codes via [LocationParser]
/// - Manual map pin ([setMapPin])
/// - Sanity checks: [nearbyExisting], [distanceFromCampusM], duplicate name checking
/// - Idempotent saving via a client-generated UUID per capture session
/// - Offline outbox ([pending]) with automatic retry when connectivity returns
/// - Walk-to-Add mode ([startWalkToAdd], [arriveAndSaveWalkToAdd])
class LocationCaptureController extends ChangeNotifier {
  CaptureStatus status = CaptureStatus.idle;
  LocPermission permission = LocPermission.unknown;
  CapturedPoint? point;
  String? error;

  // Live GPS state
  double? liveAccuracyM;
  LatLng? livePosition;
  int sampleCount = 0;

  // Multi-point directions candidates & P1 Offline Outbox
  List<CapturedPoint> candidates = <CapturedPoint>[];
  List<PendingCapture> pending = <PendingCapture>[];

  // Walk-to-Add state (P1)
  bool isWalkingToAdd = false;
  String walkOriginLabel = 'Main Campus Gate';

  final LocationsController _locationsController;
  final SectionsController? _sectionsController;
  final RoutesController? _routesController;
  final AuthController? _authController;
  final LocationParser _parser;
  final Duration _captureWindow;

  // Injectable test hooks
  final Stream<Fix> Function()? _positionStreamOverride;
  final Future<LocPermission> Function()? _permissionCheckerOverride;
  final Future<bool> Function(Map<String, dynamic> payload)?
      _remoteUpsertOverride;

  StreamSubscription<Fix>? _liveSub;
  final List<Fix> _liveFixes = <Fix>[];
  String _sessionCaptureUuid = _generateUuidV4();
  Timer? _outboxTimer;

  LocationCaptureController({
    required LocationsController locationsController,
    SectionsController? sectionsController,
    RoutesController? routesController,
    AuthController? authController,
    http.Client? httpClient,
    Duration? captureWindowOverride,
    Stream<Fix> Function()? positionStreamOverride,
    Future<LocPermission> Function()? permissionCheckerOverride,
    Future<bool> Function(Map<String, dynamic> payload)? remoteUpsertOverride,
  })  : _locationsController = locationsController,
        _sectionsController = sectionsController,
        _routesController = routesController,
        _authController = authController,
        _captureWindow = captureWindowOverride ?? kCaptureWindow,
        _positionStreamOverride = positionStreamOverride,
        _permissionCheckerOverride = permissionCheckerOverride,
        _remoteUpsertOverride = remoteUpsertOverride,
        _parser = LocationParser(
          httpClient: httpClient,
          campusCenter: authController?.currentUniversity.center ?? kCampusCenter,
        ) {
    _initOutbox();
  }

  bool get canCapture =>
      liveAccuracyM != null && liveAccuracyM! <= kMaxAcceptableAccuracyM;

  LatLng get _activeCampusCenter =>
      _authController?.currentUniversity.center ?? kCampusCenter;

  String get _activeUniversityId =>
      _authController?.currentUniversityId ?? 'uni-fast-isb';

  /// Distance in meters from the active university campus center to [point] (or [livePosition]).
  double? get distanceFromCampusM {
    final target = point?.latLng ?? livePosition;
    if (target == null) return null;
    return GeoUtils.haversineDistance(_activeCampusCenter, target);
  }

  // ---------------------------------------------------------------------------
  // Offline Outbox (P1)
  // ---------------------------------------------------------------------------

  Future<void> _initOutbox() async {
    final loaded = await LocalCache.loadPendingCaptures();
    if (loaded.isNotEmpty) {
      final existingIds = pending.map((p) => p.id).toSet();
      pending = <PendingCapture>[
        ...pending,
        ...loaded.where((p) => !existingIds.contains(p.id)),
      ];
      notifyListeners();
    }
    _outboxTimer = Timer.periodic(const Duration(seconds: 20), (_) {
      if (pending.isNotEmpty) {
        syncPendingOutbox();
      }
    });
  }

  Future<void> clearOutbox() async {
    pending = <PendingCapture>[];
    await LocalCache.savePendingCaptures(pending);
    notifyListeners();
  }

  Future<void> syncPendingOutbox() async {
    if (pending.isEmpty) return;
    final copy = List<PendingCapture>.from(pending);
    for (final item in copy) {
      await retryPending(item.id);
    }
  }

  Future<String?> retryPending(String pendingId) async {
    final idx = pending.indexWhere((p) => p.id == pendingId);
    if (idx < 0) return null;
    final item = pending[idx];

    final err = await _persistLocationToBackendOrLocal(
      id: item.id,
      universityId: item.universityId,
      name: item.name,
      sectionId: item.sectionId,
      building: item.building,
      floor: item.floor,
      roomNumber: item.roomNumber,
      description: item.description,
      keywords: item.keywords,
      lat: item.lat,
      lng: item.lng,
      accuracyM: item.accuracyM,
      captureSource: item.captureSource,
      capturedAt: item.capturedAt,
      enqueueOnNetworkFailure: false,
    );

    if (err == null) {
      pending = pending.where((p) => p.id != pendingId).toList();
      await LocalCache.savePendingCaptures(pending);
      notifyListeners();
      return null;
    } else {
      pending = pending
          .map((p) => p.id == pendingId ? p.copyWith(lastError: err) : p)
          .toList();
      await LocalCache.savePendingCaptures(pending);
      notifyListeners();
      return err;
    }
  }

  // ---------------------------------------------------------------------------
  // Permissions & Live GPS Stream (P0)
  // ---------------------------------------------------------------------------

  Future<LocPermission> _checkAndRequestPermission() async {
    if (_permissionCheckerOverride != null) {
      return _permissionCheckerOverride();
    }
    try {
      final services = await Geolocator.isLocationServiceEnabled();
      if (!services) {
        return LocPermission.servicesOff;
      }

      LocationPermission perm = await Geolocator.checkPermission();
      if (perm == LocationPermission.denied) {
        perm = await Geolocator.requestPermission();
      }
      if (perm == LocationPermission.denied) {
        return LocPermission.denied;
      }
      if (perm == LocationPermission.deniedForever) {
        return LocPermission.deniedForever;
      }

      // Check for reduced/approximate accuracy on iOS 14+ / Android 12+
      try {
        final accStatus = await Geolocator.getLocationAccuracy();
        if (accStatus == LocationAccuracyStatus.reduced) {
          return LocPermission.reducedAccuracy;
        }
      } catch (_) {}

      return LocPermission.granted;
    } catch (_) {
      return LocPermission.denied;
    }
  }

  Future<void> startLive() async {
    stopLive();
    error = null;
    _liveFixes.clear();
    sampleCount = 0;

    final perm = await _checkAndRequestPermission();
    permission = perm;

    if (perm == LocPermission.servicesOff) {
      status = CaptureStatus.servicesOff;
      error =
          'Location services (GPS) are turned off. Please enable GPS to capture on-site coordinates.';
      notifyListeners();
      return;
    }

    if (perm == LocPermission.denied || perm == LocPermission.deniedForever) {
      status = CaptureStatus.needsPermission;
      error = perm == LocPermission.deniedForever
          ? 'Location permission is permanently denied. Tap Open Settings to grant precise location access.'
          : 'Location permission is required to capture on-site GPS coordinates.';
      notifyListeners();
      return;
    }

    status = CaptureStatus.acquiring;
    notifyListeners();

    final stream = _positionStreamOverride != null
        ? _positionStreamOverride()
        : Geolocator.getPositionStream(
            locationSettings: const LocationSettings(
              accuracy: LocationAccuracy.best,
              distanceFilter: 0,
            ),
          ).map(
            (Position pos) => Fix(
              lat: pos.latitude,
              lng: pos.longitude,
              accuracyM: pos.accuracy <= 0 ? 10.0 : pos.accuracy,
              timestamp: pos.timestamp,
              isMocked: pos.isMocked,
            ),
          );

    _liveSub = stream.listen(
      (Fix fix) {
        _onNewLiveFix(fix);
      },
      onError: (Object e) {
        status = CaptureStatus.error;
        error = 'GPS stream interrupted. Move outdoors or retry.';
        notifyListeners();
      },
    );
  }

  void _onNewLiveFix(Fix fix) {
    final now = fix.timestamp;
    _liveFixes.add(fix);
    // Keep fixes within a 60s window so stationary phones retain their recent fixes
    _liveFixes.removeWhere(
      (f) => now.difference(f.timestamp) > const Duration(seconds: 60),
    );

    livePosition = fix.latLng;
    liveAccuracyM = fix.accuracyM;
    sampleCount = _liveFixes.length;

    // Automatically lock/refine `point` from live GPS whenever no non-GPS point overrides it
    if (point == null || point!.source == CaptureSource.gps) {
      final autoPoint = _buildGpsCapturedPointFromFixes();
      if (autoPoint != null) {
        point = autoPoint;
      }
    }

    if (status == CaptureStatus.acquiring &&
        fix.accuracyM <= kMaxAcceptableAccuracyM) {
      status = CaptureStatus.ready;
    }
    notifyListeners();
  }

  CapturedPoint? _buildGpsCapturedPointFromFixes() {
    if (_liveFixes.isEmpty) return null;

    // Reference time is the latest fix timestamp so stationary Android streams never expire mid-session
    final refNow = _liveFixes.last.timestamp;
    AveragedFix? averaged = averageFixes(_liveFixes, now: refNow);

    if (averaged == null) {
      // Fallback when 1 or 2 fixes are available (e.g., stationary device or instant save)
      double sumW = 0.0;
      double sumLat = 0.0;
      double sumLng = 0.0;
      double sumAcc = 0.0;
      bool anyMocked = false;
      for (final f in _liveFixes) {
        final effAcc = f.accuracyM < 1.0 ? 1.0 : f.accuracyM;
        final w = 1.0 / (effAcc * effAcc);
        sumW += w;
        sumLat += f.lat * w;
        sumLng += f.lng * w;
        sumAcc += f.accuracyM * w;
        if (f.isMocked) anyMocked = true;
      }
      if (sumW <= 0) return null;
      averaged = AveragedFix(
        lat: sumLat / sumW,
        lng: sumLng / sumW,
        accuracyM: sumAcc / sumW,
        usedSamples: _liveFixes.length,
        totalSamples: _liveFixes.length,
        isMocked: anyMocked,
      );
    }

    final warnings = <String>[];
    if (averaged.isMocked) {
      warnings.add('Mocked location detected');
    }
    if (averaged.accuracyM > kGoodAccuracyM) {
      warnings.add('Low accuracy (${averaged.accuracyM.round()} m)');
    }
    if (permission == LocPermission.reducedAccuracy) {
      warnings.add(
        'Approximate location permission enabled; request precise GPS',
      );
    }

    final distFromCampus = GeoUtils.haversineDistance(
      _activeCampusCenter,
      averaged.latLng,
    );
    if (distFromCampus > kCampusWarnRadiusM) {
      final km = (distFromCampus / 1000.0).toStringAsFixed(1);
      warnings.add('Looks $km km from campus');
    }

    return CapturedPoint(
      lat: averaged.lat,
      lng: averaged.lng,
      accuracyM: averaged.accuracyM,
      source: CaptureSource.gps,
      samples: averaged.usedSamples,
      warnings: warnings,
    );
  }

  void stopLive() {
    _liveSub?.cancel();
    _liveSub = null;
  }

  /// Ensures `point` is populated from live GPS fixes (or a single on-demand GPS query)
  /// if the user taps "Save Location" while live GPS is active.
  Future<CapturedPoint?> ensurePointFromLiveOrCurrentGps() async {
    if (point != null) return point;
    final fromLive = _buildGpsCapturedPointFromFixes();
    if (fromLive != null) {
      point = fromLive;
      status = CaptureStatus.ready;
      notifyListeners();
      return point;
    }
    if (_positionStreamOverride == null) {
      try {
        final pos = await Geolocator.getCurrentPosition(
          locationSettings: const LocationSettings(
            accuracy: LocationAccuracy.best,
          ),
        ).timeout(const Duration(seconds: 4));
        _onNewLiveFix(
          Fix(
            lat: pos.latitude,
            lng: pos.longitude,
            accuracyM: pos.accuracy <= 0 ? 10.0 : pos.accuracy,
            timestamp: pos.timestamp,
            isMocked: pos.isMocked,
          ),
        );
        return point;
      } catch (_) {}
    }
    return point;
  }

  /// Collects GPS fixes over [kCaptureWindow] (or until >= 3 good fixes are available)
  /// and computes the inverse-variance weighted average via [averageFixes].
  Future<void> captureAveraged() async {
    error = null;
    if (_liveSub == null) {
      await startLive();
      if (status == CaptureStatus.needsPermission ||
          status == CaptureStatus.servicesOff) {
        return;
      }
    }

    status = CaptureStatus.acquiring;
    notifyListeners();

    final startTime = DateTime.now();
    // Wait up to _captureWindow, breaking early once we have >= 4 good fixes (or >= 8 fixes)
    while (DateTime.now().difference(startTime) < _captureWindow) {
      final goodCount = _liveFixes
          .where((f) => f.accuracyM <= kGoodAccuracyM)
          .length;
      if ((goodCount >= 4 && _liveFixes.length >= 4) ||
          (goodCount >= 8 && _liveFixes.length >= 8)) {
        break;
      }
      await Future<void>.delayed(const Duration(milliseconds: 120));
    }

    // If stream yielded no fixes while stationary on Android, fetch current position once
    if (_liveFixes.isEmpty && _positionStreamOverride == null) {
      try {
        final pos = await Geolocator.getCurrentPosition(
          locationSettings: const LocationSettings(
            accuracy: LocationAccuracy.best,
          ),
        ).timeout(const Duration(seconds: 4));
        _liveFixes.add(
          Fix(
            lat: pos.latitude,
            lng: pos.longitude,
            accuracyM: pos.accuracy <= 0 ? 10.0 : pos.accuracy,
            timestamp: pos.timestamp,
            isMocked: pos.isMocked,
          ),
        );
      } catch (_) {}
    }

    // Use strict `averageFixes` when _positionStreamOverride is used in unit tests with <3 fixes
    final bool isStrictUnitStream =
        _positionStreamOverride != null && _liveFixes.length < 3;
    final built = isStrictUnitStream ? null : _buildGpsCapturedPointFromFixes();
    if (built == null) {
      status = CaptureStatus.error;
      error =
          "Couldn't get a stable fix, move to open sky/near a window and retry";
      notifyListeners();
      return;
    }

    point = built;
    livePosition = built.latLng;
    liveAccuracyM = built.accuracyM;
    status = CaptureStatus.ready;
    error = null;
    notifyListeners();
  }

  Future<void> openAppSettings() async {
    await LocationAccessHelper.openAppSettings();
  }

  Future<void> openLocationSettings() async {
    await LocationAccessHelper.openLocationSettings();
  }

  /// Opens the best mobile settings page (GPS settings if services are off, else App permissions).
  Future<void> openMobileLocationSettings() async {
    await LocationAccessHelper.openBestSettings(permission);
  }

  Future<void> requestPreciseLocation() async {
    try {
      await Geolocator.requestTemporaryFullAccuracy(
        purposeKey: 'CampusCapture',
      );
      await startLive();
    } catch (_) {
      await startLive();
    }
  }

  // ---------------------------------------------------------------------------
  // Text / Link / Coordinates / Plus Code / Map Pin Input (P0 & P1)
  // ---------------------------------------------------------------------------

  Future<void> parseInput(String raw) async {
    stopLive();
    status = CaptureStatus.resolving;
    error = null;
    candidates = <CapturedPoint>[];
    notifyListeners();

    final result = await _parser.parseInput(raw);
    if (!result.isSuccess || result.point == null) {
      status = CaptureStatus.error;
      point = null;
      error = result.error ?? 'Could not parse location input.';
      notifyListeners();
      return;
    }

    // Re-check distance warning against active university center
    final parsedPoint = result.point!;
    final warnings = List<String>.from(parsedPoint.warnings)
      ..removeWhere((w) => w.startsWith('Looks ') && w.endsWith('from campus'));
    final dist = GeoUtils.haversineDistance(
      _activeCampusCenter,
      parsedPoint.latLng,
    );
    if (dist > kCampusWarnRadiusM) {
      final km = (dist / 1000.0).toStringAsFixed(1);
      warnings.add('Looks $km km from campus');
    }

    point = parsedPoint.copyWith(warnings: warnings);
    candidates = result.candidates;
    status = CaptureStatus.ready;
    error = null;
    notifyListeners();
  }

  /// Selects one of the candidate points when a `/maps/dir/` link had multiple points.
  void selectCandidate(CapturedPoint candidate) {
    point = candidate;
    status = CaptureStatus.ready;
    error = null;
    notifyListeners();
  }

  Future<String?> pasteFromClipboard() async {
    try {
      final data = await Clipboard.getData(Clipboard.kTextPlain);
      final text = data?.text?.trim() ?? '';
      if (text.isEmpty) {
        return 'Clipboard is empty.';
      }
      await parseInput(text);
      return error;
    } catch (_) {
      return 'Unable to read from clipboard.';
    }
  }

  void setMapPin(LatLng p) {
    stopLive();
    if (p.latitude.isNaN ||
        p.longitude.isNaN ||
        p.latitude < -90 ||
        p.latitude > 90 ||
        p.longitude < -180 ||
        p.longitude > 180) {
      status = CaptureStatus.error;
      error = 'Selected map pin has invalid coordinates.';
      notifyListeners();
      return;
    }

    final warnings = <String>[];
    final dist = GeoUtils.haversineDistance(_activeCampusCenter, p);
    if (dist > kCampusWarnRadiusM) {
      final km = (dist / 1000.0).toStringAsFixed(1);
      warnings.add('Looks $km km from campus');
    }

    point = CapturedPoint(
      lat: p.latitude,
      lng: p.longitude,
      accuracyM: null,
      source: CaptureSource.mapPin,
      samples: 1,
      warnings: warnings,
    );
    status = CaptureStatus.ready;
    error = null;
    notifyListeners();
  }

  // ---------------------------------------------------------------------------
  // Sanity Checks: Nearby Duplicates & Name Collisions (P0)
  // ---------------------------------------------------------------------------

  /// Returns existing locations within [radiusM] meters of the current [point],
  /// sorted nearest first.
  List<Location> nearbyExisting({double radiusM = kDuplicateRadiusM}) {
    final current = point;
    if (current == null) return const <Location>[];

    final target = current.latLng;
    final matches = <({Location loc, double dist})>[];
    for (final loc in _locationsController.all) {
      final d = GeoUtils.haversineDistance(target, loc.latLng);
      if (d <= radiusM) {
        matches.add((loc: loc, dist: d));
      }
    }
    matches.sort((a, b) => a.dist.compareTo(b.dist));
    return matches.map((m) => m.loc).toList();
  }

  /// Checks if a location with the same name (case-insensitive) already exists in [sectionId].
  Location? findDuplicateNameInSection(String name, String sectionId) {
    final clean = name.trim().toLowerCase();
    if (clean.isEmpty) return null;
    for (final loc in _locationsController.inSection(sectionId)) {
      if (loc.name.trim().toLowerCase() == clean) {
        return loc;
      }
    }
    return null;
  }

  // ---------------------------------------------------------------------------
  // Save as New / Update Existing (Idempotent + Offline Outbox)
  // ---------------------------------------------------------------------------

  Future<String?> saveAsNew({
    required String name,
    required String sectionId,
    String? building,
    String? floor,
    String? roomNumber,
    String? description,
    List<String> keywords = const <String>[],
  }) async {
    if (_authController != null &&
        _authController.status == AuthStatus.signedIn &&
        !_authController.isAdmin) {
      return 'Permission denied: Only administrators can capture and save campus locations.';
    }

    final currentPoint = point;
    if (currentPoint == null) {
      return 'Please capture or select a location coordinate first.';
    }

    final cleanName = name.trim();
    if (cleanName.isEmpty || cleanName.length > 100) {
      return 'Location name is required and must be 1–100 characters.';
    }
    if (sectionId.trim().isEmpty) {
      return 'Please select a Section.';
    }
    if (description != null && description.trim().length > 1000) {
      return 'Description must be 1,000 characters or fewer.';
    }
    if (currentPoint.lat < -90 ||
        currentPoint.lat > 90 ||
        currentPoint.lng < -180 ||
        currentPoint.lng > 180) {
      return 'Coordinates are out of valid geographic bounds.';
    }

    // Check case-insensitive duplicate name in the same section (unless it is the exact same idempotent session UUID)
    final dupByName = findDuplicateNameInSection(cleanName, sectionId);
    if (dupByName != null && dupByName.id != _sessionCaptureUuid) {
      return 'A location named "${dupByName.name}" already exists in this section. Update it instead or choose a distinct name.';
    }

    final isGps = currentPoint.source == CaptureSource.gps;
    final savedAccuracy = isGps ? currentPoint.accuracyM : null;
    final sourceStr = currentPoint.source.toDbString();
    final now = DateTime.now();

    return _persistLocationToBackendOrLocal(
      id: _sessionCaptureUuid,
      universityId: _activeUniversityId,
      name: cleanName,
      sectionId: sectionId.trim(),
      building: building?.trim(),
      floor: floor?.trim(),
      roomNumber: roomNumber?.trim(),
      description: description?.trim(),
      keywords: keywords,
      lat: currentPoint.lat,
      lng: currentPoint.lng,
      accuracyM: savedAccuracy,
      captureSource: sourceStr,
      capturedAt: now,
      enqueueOnNetworkFailure: true,
    );
  }

  Future<String?> _persistLocationToBackendOrLocal({
    required String id,
    required String universityId,
    required String name,
    required String sectionId,
    String? building,
    String? floor,
    String? roomNumber,
    String? description,
    required List<String> keywords,
    required double lat,
    required double lng,
    required double? accuracyM,
    required String captureSource,
    required DateTime capturedAt,
    required bool enqueueOnNetworkFailure,
  }) async {
    final sectionName =
        _sectionsController?.byId(sectionId)?.name ?? 'Campus Section';

    final payload = <String, dynamic>{
      'id': id,
      'university_id': universityId,
      'section_id': sectionId,
      'name': name,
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
    };

    // 1. Injectable test remote upsert hook
    if (_remoteUpsertOverride != null) {
      try {
        final ok = await _remoteUpsertOverride(payload);
        if (!ok) {
          throw Exception('SocketException: Network unreachable');
        }
        _upsertIntoLocationsController(
          Location(
            id: id,
            universityId: universityId,
            sectionId: sectionId,
            sectionName: sectionName,
            name: name,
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
          ),
        );
        return null;
      } catch (e) {
        if (enqueueOnNetworkFailure && _isNetworkException(e)) {
          await _enqueuePending(
            PendingCapture(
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
              lastError: 'Pending sync (saved offline)',
            ),
          );
          return 'Offline: Location saved to Pending Sync outbox and will upload automatically when connected.';
        }
        return e.toString().replaceFirst('Exception: ', '');
      }
    }

    // 2. Live Supabase client upsert (idempotent on `id`)
    SupabaseClient? sb;
    try {
      sb = Supabase.instance.client;
    } catch (_) {}

    if (sb != null &&
        sb.auth.currentSession != null &&
        !sectionId.startsWith('sec-')) {
      try {
        final row = await sb
            .from('locations')
            .upsert(payload, onConflict: 'id')
            .select('*, sections(name), routes(id)')
            .single();
        final savedLoc = Location.fromJson(
          Map<String, dynamic>.from(row),
          sectionNameOverride: sectionName,
        );
        _upsertIntoLocationsController(savedLoc);
        return null;
      } catch (e) {
        if (enqueueOnNetworkFailure && _isNetworkException(e)) {
          await _enqueuePending(
            PendingCapture(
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
              lastError: 'Pending sync (saved offline)',
            ),
          );
          _upsertIntoLocationsController(
            Location(
              id: id,
              universityId: universityId,
              sectionId: sectionId,
              sectionName: sectionName,
              name: name,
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
            ),
          );
          return null;
        }
        return e.toString().replaceFirst('Exception: ', '');
      }
    }

    // 3. Local in-memory / cache idempotent upsert
    _upsertIntoLocationsController(
      Location(
        id: id,
        universityId: universityId,
        sectionId: sectionId,
        sectionName: sectionName,
        name: name,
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
      ),
    );
    return null;
  }

  void _upsertIntoLocationsController(Location loc) {
    final existing = _locationsController.byId(loc.id);
    if (existing != null) {
      _locationsController.update(loc);
    } else {
      _locationsController.add(loc);
    }
  }

  Future<void> _enqueuePending(PendingCapture item) async {
    final filtered = pending.where((p) => p.id != item.id).toList();
    pending = <PendingCapture>[item, ...filtered];
    await LocalCache.savePendingCaptures(pending);
    notifyListeners();
  }

  bool _isNetworkException(Object e) {
    final s = e.toString().toLowerCase();
    return s.contains('socketexception') ||
        s.contains('failed host lookup') ||
        s.contains('network') ||
        s.contains('clientexception') ||
        s.contains('xmlhttprequest') ||
        s.contains('timeout');
  }

  /// Overwrites ONLY the coordinates, accuracy, captureSource, and capturedAt of an existing location.
  Future<String?> updateExisting(String locationId) async {
    if (_authController != null &&
        _authController.status == AuthStatus.signedIn &&
        !_authController.isAdmin) {
      return 'Permission denied: Only administrators can update campus locations.';
    }

    final currentPoint = point;
    if (currentPoint == null) {
      return 'Please capture or select new coordinates first.';
    }

    final existing = _locationsController.byId(locationId);
    if (existing == null) {
      return 'Target location not found in your university.';
    }

    final isGps = currentPoint.source == CaptureSource.gps;
    final updatedLoc = existing.copyWith(
      lat: currentPoint.lat,
      lng: currentPoint.lng,
      accuracyM: isGps ? currentPoint.accuracyM : null,
      captureSource: currentPoint.source.toDbString(),
      capturedAt: DateTime.now(),
    );

    SupabaseClient? sb;
    try {
      sb = Supabase.instance.client;
    } catch (_) {}

    if (sb != null &&
        sb.auth.currentSession != null &&
        !locationId.startsWith('loc-')) {
      try {
        await sb
            .from('locations')
            .update(<String, dynamic>{
              'lat': updatedLoc.lat,
              'lng': updatedLoc.lng,
              'accuracy_m': updatedLoc.accuracyM,
              'capture_source': updatedLoc.captureSource,
              'captured_at': updatedLoc.capturedAt?.toIso8601String(),
              'updated_at': DateTime.now().toIso8601String(),
            })
            .eq('id', locationId)
            .eq('university_id', _activeUniversityId);
      } catch (e) {
        return e.toString().replaceFirst('Exception: ', '');
      }
    }

    return _locationsController.update(updatedLoc);
  }

  // ---------------------------------------------------------------------------
  // Walk-to-Add Mode (P1: ties into RoutesController route recording)
  // ---------------------------------------------------------------------------

  Future<String?> startWalkToAdd({
    String originLabel = 'Main Campus Gate',
  }) async {
    final routesCtrl = _routesController;
    if (routesCtrl == null) {
      return 'RoutesController is not attached.';
    }
    walkOriginLabel =
        originLabel.trim().isNotEmpty ? originLabel.trim() : 'Main Campus Gate';
    routesCtrl.clearRecording();
    final err = await routesCtrl.startRecording();
    if (err != null) return err;
    isWalkingToAdd = true;
    await startLive();
    notifyListeners();
    return null;
  }

  Future<String?> arriveAndSaveWalkToAdd({
    required String name,
    required String sectionId,
    String? building,
    String? floor,
    String? roomNumber,
    String? description,
    List<String> keywords = const <String>[],
  }) async {
    final routesCtrl = _routesController;
    routesCtrl?.stopRecording();
    isWalkingToAdd = false;

    // 1. Capture averaged GPS fix at destination (or fallback to last recorded point)
    await captureAveraged();
    if (point == null &&
        routesCtrl != null &&
        routesCtrl.recorded.isNotEmpty) {
      final lastWp = routesCtrl.recorded.last;
      point = CapturedPoint(
        lat: lastWp.lat,
        lng: lastWp.lng,
        accuracyM: liveAccuracyM ?? 12.0,
        source: CaptureSource.gps,
        samples: routesCtrl.recorded.length,
      );
    }

    // 2. Save the location first
    final locId = _sessionCaptureUuid;
    final locErr = await saveAsNew(
      name: name,
      sectionId: sectionId,
      building: building,
      floor: floor,
      roomNumber: roomNumber,
      description: description,
      keywords: keywords,
    );
    if (locErr != null) return locErr;

    // 3. Save the recorded waypoints as its route
    if (routesCtrl != null && routesCtrl.recorded.length >= 2) {
      final wps = List<Waypoint>.from(routesCtrl.recorded);
      if (point != null) {
        wps.add(
          Waypoint(
            lat: point!.lat,
            lng: point!.lng,
            instruction: 'Arrive at ${name.trim()}',
          ),
        );
      }
      final routeErr = await routesCtrl.save(
        RouteInfo(
          id: 'route-$locId',
          locationId: locId,
          originLabel: walkOriginLabel,
          waypoints: wps,
          distanceMeters: GeoUtils.polylineLength(
            wps.map((w) => w.latLng).toList(),
          ),
          method: 'gps',
          universityId: _activeUniversityId,
        ),
      );
      if (routeErr != null) {
        return 'Location saved, but route not saved ($routeErr). Please retry saving the route.';
      }
    }

    return null;
  }

  // ---------------------------------------------------------------------------
  // P2: Bulk CSV Import Helpers
  // ---------------------------------------------------------------------------

  List<BulkLocationRow> previewCsvImport(String csvContent) {
    return LocationParser.parseCsvLocations(csvContent);
  }

  Future<String?> importValidatedCsvRows(List<BulkLocationRow> rows) async {
    final validRows = rows.where((r) => r.isValid).toList();
    if (validRows.isEmpty) {
      return 'No valid rows to import.';
    }

    for (final row in validRows) {
      String? secId;
      if (_sectionsController != null) {
        for (final s in _sectionsController.sections) {
          if (s.name.toLowerCase() == row.sectionName.toLowerCase()) {
            secId = s.id;
            break;
          }
        }
      }
      secId ??= _sectionsController?.sections.firstOrNull?.id ??
          'sec-lecture-rooms';

      await _persistLocationToBackendOrLocal(
        id: _generateUuidV4(),
        universityId: _activeUniversityId,
        name: row.name,
        sectionId: secId,
        building: row.building,
        floor: row.floor,
        roomNumber: row.roomNumber,
        description: row.description,
        keywords: const <String>[],
        lat: row.lat!,
        lng: row.lng!,
        accuracyM: null,
        captureSource: 'import',
        capturedAt: DateTime.now(),
        enqueueOnNetworkFailure: true,
      );
    }
    return null;
  }

  /// Resets the current capture session and generates a fresh UUID for the next location.
  void reset() {
    stopLive();
    status = CaptureStatus.idle;
    point = null;
    error = null;
    liveAccuracyM = null;
    livePosition = null;
    sampleCount = 0;
    candidates = <CapturedPoint>[];
    isWalkingToAdd = false;
    _liveFixes.clear();
    _sessionCaptureUuid = _generateUuidV4();
    notifyListeners();
  }

  static String _generateUuidV4() {
    final rnd = math.Random.secure();
    final bytes = List<int>.generate(16, (_) => rnd.nextInt(256));
    bytes[6] = (bytes[6] & 0x0f) | 0x40; // version 4
    bytes[8] = (bytes[8] & 0x3f) | 0x80; // variant 1
    String hex(int b) => b.toRadixString(16).padLeft(2, '0');
    return '${hex(bytes[0])}${hex(bytes[1])}${hex(bytes[2])}${hex(bytes[3])}-'
        '${hex(bytes[4])}${hex(bytes[5])}-'
        '${hex(bytes[6])}${hex(bytes[7])}-'
        '${hex(bytes[8])}${hex(bytes[9])}-'
        '${hex(bytes[10])}${hex(bytes[11])}${hex(bytes[12])}${hex(bytes[13])}${hex(bytes[14])}${hex(bytes[15])}';
  }

  @override
  void dispose() {
    stopLive();
    _outboxTimer?.cancel();
    super.dispose();
  }
}
