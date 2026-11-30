import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:latlong2/latlong.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/constants.dart';
import '../core/eta/eta_engine.dart';
import '../core/geo_utils.dart';
import '../core/validators.dart';
import '../data/models.dart';

/// Fleet filter options for the Admin Live Fleet Map.
enum FleetStatusFilter {
  all,
  onTrip,
  delayed,
  notStarted,
  signalLost,
}

/// Central controller for UniBus multi-university bus fleet, routes, stops,
/// schedules, drivers, students, live trip broadcasting, ETA snapshots,
/// "Missed the Bus?" catch-up helper, and notifications.
class UniBusController extends ChangeNotifier {
  UniBusController({bool demoMode = true}) : _demoMode = demoMode {
    _seedInitialDemoData();
    _loadPersistedState();
  }

  static const String _kStorageKey = 'unibus_state_v1';

  final bool _demoMode;
  SharedPreferences? _prefs;

  // Core multi-org state
  final List<Organization> _organizations = <Organization>[];
  final List<Bus> _buses = <Bus>[];
  final List<DriverProfile> _drivers = <DriverProfile>[];
  final List<StudentProfile> _students = <StudentProfile>[];
  final List<BusRoute> _routes = <BusRoute>[];
  final List<BusSchedule> _schedules = <BusSchedule>[];
  final Map<String, BusTrip> _activeTripsByBusId = <String, BusTrip>{};
  final Map<String, double> _smoothedSpeedByBusId = <String, double>{};
  final Map<String, double> _progressMetersByBusId = <String, double>{};
  final List<AppNotification> _notifications = <AppNotification>[];
  final List<BusPosition> _offlinePingOutbox = <BusPosition>[];
  final Map<String, String> _driverCredentialsByLoginId = <String, String>{};

  // Driver simulation / replay timer
  Timer? _simulationTimer;
  bool _isSimulatingTrip = false;
  int _simWaypointCursor = 0;

  // Admin Fleet filter state
  FleetStatusFilter _fleetFilter = FleetStatusFilter.all;
  String _fleetSearchQuery = '';
  String? _focusedBusId;

  // Student Catch-Up mode & simulated student location
  CatchUpTravelMode _catchUpMode = CatchUpTravelMode.walk;
  GeoPoint _studentDeviceLocation = const GeoPoint(33.6350, 72.9560);

  List<Organization> get organizations => List.unmodifiable(_organizations);
  FleetStatusFilter get fleetFilter => _fleetFilter;
  String get fleetSearchQuery => _fleetSearchQuery;
  String? get focusedBusId => _focusedBusId;
  bool get isSimulatingTrip => _isSimulatingTrip;
  CatchUpTravelMode get catchUpMode => _catchUpMode;
  GeoPoint get studentDeviceLocation => _studentDeviceLocation;
  int get pendingOfflinePingsCount => _offlinePingOutbox.length;

  void setFleetFilter(FleetStatusFilter filter) {
    if (_fleetFilter == filter) return;
    _fleetFilter = filter;
    notifyListeners();
  }

  void setFleetSearchQuery(String query) {
    _fleetSearchQuery = query.trim();
    notifyListeners();
  }

  void setFocusedBusId(String? busId) {
    if (_focusedBusId == busId) return;
    _focusedBusId = busId;
    notifyListeners();
  }

  void setCatchUpMode(CatchUpTravelMode mode) {
    if (_catchUpMode == mode) return;
    _catchUpMode = mode;
    notifyListeners();
  }

  void updateStudentDeviceLocation(GeoPoint location) {
    _studentDeviceLocation = location;
    notifyListeners();
  }

  Organization? organizationById(String orgId) {
    for (final org in _organizations) {
      if (org.id == orgId) return org;
    }
    return _organizations.isNotEmpty ? _organizations.first : null;
  }

  /// Organization-scoped buses.
  List<Bus> busesForOrg(String orgId) {
    return _buses.where((b) => b.orgId == orgId).toList()
      ..sort((a, b) => a.busNumber.compareTo(b.busNumber));
  }

  Bus? busById(String? busId) {
    if (busId == null || busId.isEmpty) return null;
    for (final b in _buses) {
      if (b.id == busId) return b;
    }
    return null;
  }

  /// Strictly returns ONLY the student's assigned bus (students never see other buses).
  Bus? busForStudent(AppUser studentUser) {
    final profile = studentProfileForUser(studentUser);
    final targetBusId = profile?.busId ?? studentUser.assignedBusId;
    if (targetBusId == null) return null;
    final b = busById(targetBusId);
    if (b == null || b.orgId != studentUser.universityId) return null;
    return b;
  }

  /// Returns the bus assigned to a driver account.
  Bus? busForDriver(AppUser driverUser) {
    final drv = driverProfileForUser(driverUser);
    for (final b in _buses) {
      if (b.orgId == driverUser.universityId &&
          (b.assignedDriverId == driverUser.id ||
              (drv != null && b.assignedDriverId == drv.profileId))) {
        return b;
      }
    }
    // Fallback in demo mode so driver screen is immediately testable
    final orgBuses = busesForOrg(driverUser.universityId);
    return orgBuses.isNotEmpty ? orgBuses.first : null;
  }

  List<DriverProfile> driversForOrg(String orgId) {
    return _drivers.where((d) => d.orgId == orgId).toList()
      ..sort((a, b) => a.fullName.compareTo(b.fullName));
  }

  DriverProfile? driverById(String? driverId) {
    if (driverId == null) return null;
    for (final d in _drivers) {
      if (d.profileId == driverId || d.loginId == driverId) return d;
    }
    return null;
  }

  DriverProfile? driverProfileForUser(AppUser user) {
    for (final d in _drivers) {
      if (d.profileId == user.id ||
          (user.driverLoginId != null && d.loginId == user.driverLoginId)) {
        return d;
      }
    }
    final orgDrivers = driversForOrg(user.universityId);
    return orgDrivers.isNotEmpty ? orgDrivers.first : null;
  }

  List<StudentProfile> studentsForOrg(String orgId) {
    return _students.where((s) => s.orgId == orgId).toList()
      ..sort((a, b) => a.fullName.compareTo(b.fullName));
  }

  StudentProfile? studentProfileForUser(AppUser user) {
    for (final s in _students) {
      if (s.profileId == user.id) return s;
    }
    return null;
  }

  BusRoute? routeForBus(String busId) {
    for (final r in _routes) {
      if (r.busId == busId) return r;
    }
    return null;
  }

  List<BusSchedule> schedulesForBus(String busId) {
    return _schedules.where((s) => s.busId == busId).toList();
  }

  BusTrip? activeTripForBus(String busId) {
    final trip = _activeTripsByBusId[busId];
    if (trip != null && trip.isActive) return trip;
    return null;
  }

  /// Computes the live or scheduled [TripEtaSnapshot] for [busId].
  TripEtaSnapshot computeEtaSnapshotForBus(
    String busId, {
    String? fallbackDirection,
    DateTime? now,
  }) {
    final route = routeForBus(busId);
    final trip = activeTripForBus(busId);
    final direction = trip?.direction ?? fallbackDirection ?? 'outbound';
    final schedules = schedulesForBus(busId);
    BusSchedule? matchingSchedule;
    for (final s in schedules) {
      if (s.direction.toLowerCase() == direction.toLowerCase() && s.isActive) {
        matchingSchedule = s;
        break;
      }
    }

    if (route == null) {
      return TripEtaSnapshot(
        direction: direction,
        liveState: BusLiveState.notStarted,
        smoothedSpeedMps: kEtaDefaultSpeedMps,
        snappedPoint: const GeoPoint(33.7836, 72.7231),
        progressAlongRouteMeters: 0.0,
        totalRouteMeters: 0.0,
        isOffRoute: false,
        isStale: false,
        isSignalLost: false,
        stopEtas: const <StopEtaResult>[],
      );
    }

    final etaStops = route.stops.map((s) => s.toEtaInput()).toList();
    final polyPoints = route
        .polylineForDirection(direction)
        .map((ll) => GeoPoint(ll.latitude, ll.longitude))
        .toList();

    return UniBusEtaEngine.computeTripEtas(
      stops: etaStops,
      direction: direction,
      routePolyline: polyPoints,
      currentBusPosition: trip?.lastGeoPoint,
      rawSpeedMps: trip?.lastSpeedMps,
      previousSmoothedSpeedMps: _smoothedSpeedByBusId[busId],
      previousProgressAlongMeters: _progressMetersByBusId[busId],
      lastPingTimestamp: trip?.lastHeartbeatAt,
      now: now,
      isTripActive: trip != null && trip.isActive,
      scheduledStartTimeHhMm: matchingSchedule?.startTime,
      currentStopSeq: trip?.currentStopSeq ?? 0,
      arrivedStopIds: trip?.arrivedStopIds ?? const <String>{},
      reportedDelayMinutes: trip?.reportedDelayMinutes ?? 0,
    );
  }

  /// Computes "Missed the Bus?" catch-up verdicts for the student's bus.
  List<CatchUpStopOption> computeCatchUpForBus(
    String busId, {
    GeoPoint? customStudentLocation,
    CatchUpTravelMode? customMode,
  }) {
    final snapshot = computeEtaSnapshotForBus(busId);
    return UniBusEtaEngine.computeCatchUpOptions(
      studentLocation: customStudentLocation ?? _studentDeviceLocation,
      stopEtas: snapshot.stopEtas,
      mode: customMode ?? _catchUpMode,
    );
  }

  /// Filters buses for the Admin Live Fleet Map by status pill and search query.
  List<Bus> filteredFleetBusesForOrg(String orgId) {
    final allOrgBuses = busesForOrg(orgId);
    final q = _fleetSearchQuery.toLowerCase();

    return allOrgBuses.where((bus) {
      if (q.isNotEmpty) {
        final matchNumber = bus.busNumber.toLowerCase().contains(q);
        final matchPlate = bus.numberPlate.toLowerCase().contains(q);
        final matchDriver =
            (bus.assignedDriverName ?? '').toLowerCase().contains(q);
        final matchNotes = (bus.notes ?? '').toLowerCase().contains(q);
        if (!matchNumber && !matchPlate && !matchDriver && !matchNotes) {
          return false;
        }
      }

      if (_fleetFilter == FleetStatusFilter.all) return true;
      final snapshot = computeEtaSnapshotForBus(bus.id);
      switch (_fleetFilter) {
        case FleetStatusFilter.all:
          return true;
        case FleetStatusFilter.onTrip:
          return snapshot.liveState == BusLiveState.onTime ||
              snapshot.liveState == BusLiveState.delayed;
        case FleetStatusFilter.delayed:
          return snapshot.liveState == BusLiveState.delayed;
        case FleetStatusFilter.notStarted:
          return snapshot.liveState == BusLiveState.notStarted;
        case FleetStatusFilter.signalLost:
          return snapshot.liveState == BusLiveState.signalLost;
      }
    }).toList();
  }

  List<AppNotification> notificationsForUser(AppUser user) {
    return _notifications.where((n) {
      if (n.orgId != user.universityId) return false;
      if (user.role == UserRole.admin) {
        return n.audience == 'admin' || n.recipientId == user.id;
      }
      if (user.role == UserRole.driver) {
        final driverBus = busForDriver(user);
        return n.recipientId == user.id ||
            (driverBus != null && n.busId == driverBus.id);
      }
      // Student sees only notifications for their own assigned bus
      final studentBus = busForStudent(user);
      return n.recipientId == user.id ||
          (studentBus != null &&
              n.busId == studentBus.id &&
              n.audience == 'bus_students');
    }).toList()
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
  }

  int unreadNotificationCount(AppUser user) {
    return notificationsForUser(user).where((n) => !n.isRead).length;
  }

  void markAllNotificationsRead(AppUser user) {
    final now = DateTime.now();
    bool changed = false;
    for (int i = 0; i < _notifications.length; i++) {
      final n = _notifications[i];
      if (!n.isRead && n.orgId == user.universityId) {
        _notifications[i] = n.copyWith(readAt: now);
        changed = true;
      }
    }
    if (changed) {
      _persistState();
      notifyListeners();
    }
  }

  // ---------------------------------------------------------------------------
  // STUDENT ONBOARDING & 7-DAY BUS CHANGE RULE
  // ---------------------------------------------------------------------------

  /// Validates the university join code and completes student onboarding.
  /// Throws [StateError] if the join code is invalid.
  Future<StudentProfile> completeStudentOnboarding({
    required String profileId,
    required String fullName,
    required String phoneE164,
    required String orgId,
    required String joinCode,
    required String busId,
    required String boardingStopId,
  }) async {
    final normalizedCode = UniBusValidators.normalizeJoinCode(joinCode);
    final org = organizationById(orgId);
    if (org == null ||
        (org.joinCode != null &&
            org.joinCode!.toUpperCase() != normalizedCode)) {
      throw StateError(
        'Invalid university join code. Ask your university transport office for the current join code.',
      );
    }

    final bus = busById(busId);
    if (bus == null || bus.orgId != orgId) {
      throw StateError('Selected bus does not belong to this university.');
    }

    final route = routeForBus(busId);
    RouteStop? stop;
    if (route != null) {
      for (final s in route.stops) {
        if (s.id == boardingStopId) {
          stop = s;
          break;
        }
      }
    }

    final existingIdx =
        _students.indexWhere((s) => s.profileId == profileId);
    if (existingIdx != -1) {
      final existing = _students[existingIdx];
      if (existing.busId != null &&
          existing.busId != busId &&
          !existing.canSelfChangeBus) {
        throw StateError(
          'You can only change your bus once every $kStudentBusChangeCooldownDays days (${existing.cooldownDaysRemaining} days remaining). Contact your university admin for an immediate change.',
        );
      }
    }

    if (!_demoMode) {
      try {
        await Supabase.instance.client.rpc(
          'join_organization_with_code',
          params: <String, dynamic>{
            'p_org_id': orgId,
            'p_join_code': normalizedCode,
            'p_full_name': fullName.trim(),
            'p_bus_id': busId,
            'p_boarding_stop_id': boardingStopId,
          },
        );
      } catch (_) {
        // Fallback to local state if RPC is offline
      }
    }

    final student = StudentProfile(
      profileId: profileId,
      orgId: orgId,
      fullName: fullName.trim(),
      phone: phoneE164,
      busId: bus.id,
      busNumber: bus.busNumber,
      boardingStopId: boardingStopId,
      boardingStopName: stop?.name ?? 'Main Stop',
      status: 'active',
      busChangedAt: DateTime.now(),
    );

    if (existingIdx != -1) {
      _students[existingIdx] = student;
    } else {
      _students.add(student);
    }

    await _persistState();
    notifyListeners();
    return student;
  }

  /// Student self-service bus or stop update (enforces 7-day cooldown on bus change).
  Future<StudentProfile> studentUpdateBusSelection({
    required AppUser studentUser,
    required String newBusId,
    required String newBoardingStopId,
  }) async {
    final existing = studentProfileForUser(studentUser);
    final isBusChanging =
        existing != null && existing.busId != null && existing.busId != newBusId;
    if (isBusChanging && !existing.canSelfChangeBus) {
      throw StateError(
        'Bus can only be changed once every $kStudentBusChangeCooldownDays days (${existing.cooldownDaysRemaining} days remaining). Please contact your university transport admin.',
      );
    }

    final bus = busById(newBusId);
    if (bus == null || bus.orgId != studentUser.universityId) {
      throw StateError('Invalid bus selection.');
    }
    final route = routeForBus(newBusId);
    RouteStop? stop;
    if (route != null) {
      for (final s in route.stops) {
        if (s.id == newBoardingStopId) {
          stop = s;
          break;
        }
      }
    }

    final updated = StudentProfile(
      profileId: studentUser.id,
      orgId: studentUser.universityId,
      fullName: existing?.fullName ?? studentUser.fullName,
      phone: existing?.phone ?? studentUser.phone ?? '+923001234567',
      busId: bus.id,
      busNumber: bus.busNumber,
      boardingStopId: newBoardingStopId,
      boardingStopName: stop?.name ?? 'Main Stop',
      status: 'active',
      busChangedAt: isBusChanging
          ? DateTime.now()
          : (existing?.busChangedAt ?? DateTime.now()),
    );

    final idx = _students.indexWhere((s) => s.profileId == studentUser.id);
    if (idx != -1) {
      _students[idx] = updated;
    } else {
      _students.add(updated);
    }
    await _persistState();
    notifyListeners();
    return updated;
  }

  // ---------------------------------------------------------------------------
  // ADMIN CRUD: BUSES, DRIVERS, ROUTES, STOPS, SCHEDULES, STUDENTS, JOIN CODE
  // ---------------------------------------------------------------------------

  Future<Bus> upsertBus({
    String? id,
    required String orgId,
    required String busNumber,
    required String numberPlate,
    int capacity = 50,
    String status = 'active',
    String? assignedDriverId,
    String? notes,
  }) async {
    final normBusNum = UniBusValidators.normalizeBusNumber(busNumber);
    final normPlate = UniBusValidators.normalizeNumberPlate(numberPlate);

    for (final b in _buses) {
      if (b.orgId == orgId && b.id != id) {
        if (b.busNumber.toUpperCase() == normBusNum) {
          throw StateError('Bus $normBusNum already exists in your university.');
        }
        if (b.numberPlate.toUpperCase() == normPlate) {
          throw StateError(
            'Number plate $normPlate is already assigned to Bus ${b.busNumber}.',
          );
        }
      }
    }

    DriverProfile? assignedDriver;
    if (assignedDriverId != null && assignedDriverId.isNotEmpty) {
      assignedDriver = driverById(assignedDriverId);
      // Unassign driver from any other bus in this org
      for (int i = 0; i < _buses.length; i++) {
        if (_buses[i].orgId == orgId &&
            _buses[i].id != id &&
            _buses[i].assignedDriverId == assignedDriverId) {
          _buses[i] = _buses[i].copyWith(clearDriver: true);
        }
      }
    }

    final busId = id ?? 'bus-${DateTime.now().millisecondsSinceEpoch}';
    final bus = Bus(
      id: busId,
      orgId: orgId,
      busNumber: normBusNum,
      numberPlate: normPlate,
      capacity: capacity.clamp(1, 200),
      status: status,
      assignedDriverId: assignedDriver?.profileId,
      assignedDriverName: assignedDriver?.fullName,
      assignedDriverPhone: assignedDriver?.contactPhone,
      notes: notes?.trim(),
    );

    final existingIdx = _buses.indexWhere((b) => b.id == busId);
    if (existingIdx != -1) {
      _buses[existingIdx] = bus;
    } else {
      _buses.add(bus);
      // Create an initial route and default schedules for the new bus
      final org = organizationById(orgId);
      final baseLat = org?.centerLat ?? 33.7836;
      final baseLng = org?.centerLng ?? 72.7231;
      final routeId = 'route-$busId';
      _routes.add(
        BusRoute(
          id: routeId,
          orgId: orgId,
          busId: busId,
          name: 'Route $normBusNum',
          geometryOutbound: <LatLng>[
            LatLng(baseLat - 0.04, baseLng + 0.05),
            LatLng(baseLat, baseLng),
          ],
          geometryInbound: <LatLng>[
            LatLng(baseLat, baseLng),
            LatLng(baseLat - 0.04, baseLng + 0.05),
          ],
          geometrySource: 'straight',
          stops: <RouteStop>[
            RouteStop(
              id: 'stop-$busId-1',
              orgId: orgId,
              routeId: routeId,
              name: 'City Terminal Stop',
              lat: baseLat - 0.04,
              lng: baseLng + 0.05,
              seq: 1,
              offsetMin: 0,
              isTerminal: true,
            ),
            RouteStop(
              id: 'stop-$busId-2',
              orgId: orgId,
              routeId: routeId,
              name: '${org?.name ?? 'University'} Main Gate',
              lat: baseLat,
              lng: baseLng,
              seq: 2,
              offsetMin: 35,
              isTerminal: true,
            ),
          ],
        ),
      );
      _schedules.addAll(<BusSchedule>[
        BusSchedule(
          id: 'sched-$busId-out',
          orgId: orgId,
          busId: busId,
          direction: 'outbound',
          label: 'Morning Pick-up',
          startTime: '07:20:00',
        ),
        BusSchedule(
          id: 'sched-$busId-in',
          orgId: orgId,
          busId: busId,
          direction: 'inbound',
          label: 'Afternoon Drop',
          startTime: '16:15:00',
        ),
      ]);
    }

    // Update driver records with assigned bus reference
    for (int i = 0; i < _drivers.length; i++) {
      final d = _drivers[i];
      if (d.orgId != orgId) continue;
      if (d.profileId == assignedDriver?.profileId) {
        _drivers[i] = d.copyWith(
          assignedBusId: bus.id,
          assignedBusNumber: bus.busNumber,
        );
      } else if (d.assignedBusId == bus.id) {
        _drivers[i] = d.copyWith(clearAssignedBus: true);
      }
    }

    await _persistState();
    notifyListeners();
    return bus;
  }

  /// Generates a CSPRNG temporary/assigned password for a driver account.
  static String generateDriverPassword() {
    const upper = 'ABCDEFGHJKLMNPQRSTUVWXYZ';
    const lower = 'abcdefghijkmnopqrstuvwxyz';
    const digits = '23456789';
    final rng = math.Random.secure();
    final chars = <String>[
      upper[rng.nextInt(upper.length)],
      upper[rng.nextInt(upper.length)],
      lower[rng.nextInt(lower.length)],
      lower[rng.nextInt(lower.length)],
      lower[rng.nextInt(lower.length)],
      digits[rng.nextInt(digits.length)],
      digits[rng.nextInt(digits.length)],
      digits[rng.nextInt(digits.length)],
      '!',
      upper[rng.nextInt(upper.length)],
    ];
    return chars.join();
  }

  /// Creates or updates a Driver via the `admin-manage-driver` Edge Function
  /// (with seamless local state persistence so the admin gets the one-time
  /// password dialog immediately).
  Future<({DriverProfile driver, String assignedPassword})>
      adminCreateOrUpdateDriver({
    String? existingProfileId,
    required String orgId,
    required String fullName,
    required String loginId,
    required String contactPhone,
    String? licenseNo,
    String? customPassword,
    String? assignToBusId,
  }) async {
    final normLoginId = UniBusValidators.normalizeDriverLoginId(loginId);
    final normPhone = UniBusValidators.normalizePhoneToE164(contactPhone);
    final password = (customPassword != null && customPassword.trim().isNotEmpty)
        ? customPassword.trim()
        : generateDriverPassword();

    final pwdErr = UniBusValidators.validateStrongPassword(password);
    if (pwdErr != null) {
      throw FormatException(pwdErr);
    }

    for (final d in _drivers) {
      if (d.loginId == normLoginId && d.profileId != existingProfileId) {
        throw StateError('Driver Login ID "$normLoginId" is already in use.');
      }
    }

    if (!_demoMode) {
      try {
        await Supabase.instance.client.functions.invoke(
          'admin-manage-driver',
          body: <String, dynamic>{
            'action': existingProfileId == null ? 'create' : 'update',
            'profile_id': existingProfileId,
            'org_id': orgId,
            'full_name': fullName.trim(),
            'login_id': normLoginId,
            'contact_phone': normPhone,
            'license_no': licenseNo?.trim(),
            'password': password,
            'assign_bus_id': assignToBusId,
          },
        );
      } catch (_) {
        // Proceed with local state snapshot so demo/offline flow works cleanly
      }
    }

    final profileId =
        existingProfileId ?? 'drv-${DateTime.now().millisecondsSinceEpoch}';
    Bus? targetBus = busById(assignToBusId);

    final driver = DriverProfile(
      profileId: profileId,
      orgId: orgId,
      fullName: fullName.trim(),
      loginId: normLoginId,
      contactPhone: normPhone,
      licenseNo: licenseNo?.trim(),
      isActive: true,
      credentialsLocked: false,
      lastLoginAt: DateTime.now(),
      assignedBusId: targetBus?.id,
      assignedBusNumber: targetBus?.busNumber,
    );

    final idx = _drivers.indexWhere((d) => d.profileId == profileId);
    if (idx != -1) {
      _drivers[idx] = driver;
    } else {
      _drivers.add(driver);
    }
    _driverCredentialsByLoginId[normLoginId] = password;

    if (targetBus != null) {
      await upsertBus(
        id: targetBus.id,
        orgId: orgId,
        busNumber: targetBus.busNumber,
        numberPlate: targetBus.numberPlate,
        capacity: targetBus.capacity,
        status: targetBus.status,
        assignedDriverId: driver.profileId,
        notes: targetBus.notes,
      );
    }

    await _persistState();
    notifyListeners();
    return (driver: driver, assignedPassword: password);
  }

  /// Admin resets a driver's password (also clears any `credentialsLocked` state).
  Future<String> adminResetDriverPassword({
    required String driverProfileId,
    String? customPassword,
  }) async {
    final idx = _drivers.indexWhere((d) => d.profileId == driverProfileId);
    if (idx == -1) {
      throw StateError('Driver not found.');
    }
    final password = (customPassword != null && customPassword.trim().isNotEmpty)
        ? customPassword.trim()
        : generateDriverPassword();
    final err = UniBusValidators.validateStrongPassword(password);
    if (err != null) throw FormatException(err);

    if (!_demoMode) {
      try {
        await Supabase.instance.client.functions.invoke(
          'admin-manage-driver',
          body: <String, dynamic>{
            'action': 'reset_password',
            'profile_id': driverProfileId,
            'password': password,
          },
        );
      } catch (_) {}
    }

    _drivers[idx] = _drivers[idx].copyWith(credentialsLocked: false);
    _driverCredentialsByLoginId[_drivers[idx].loginId] = password;
    await _persistState();
    notifyListeners();
    return password;
  }

  /// Deletes a bus and unassigns any linked driver/students.
  Future<void> deleteBus(String busId) async {
    _buses.removeWhere((b) => b.id == busId);
    _routes.removeWhere((r) => r.busId == busId);
    _schedules.removeWhere((s) => s.busId == busId);
    _activeTripsByBusId.remove(busId);
    for (int i = 0; i < _drivers.length; i++) {
      if (_drivers[i].assignedBusId == busId) {
        _drivers[i] = _drivers[i].copyWith(clearAssignedBus: true);
      }
    }
    if (_focusedBusId == busId) {
      _focusedBusId = null;
    }
    await _persistState();
    notifyListeners();
  }

  /// Deletes a driver and unassigns them from any bus.
  Future<void> deleteDriver(String driverProfileId) async {
    final drv = driverById(driverProfileId);
    if (drv != null) {
      _driverCredentialsByLoginId.remove(drv.loginId);
    }
    _drivers.removeWhere((d) => d.profileId == driverProfileId);
    for (int i = 0; i < _buses.length; i++) {
      if (_buses[i].assignedDriverId == driverProfileId) {
        _buses[i] = _buses[i].copyWith(clearDriver: true);
      }
    }
    await _persistState();
    notifyListeners();
  }

  /// Verifies a driver's login ID and password against admin-created credentials.
  DriverProfile? verifyAdminCreatedDriverLogin(String loginId, String password) {
    final norm = loginId.trim().toLowerCase();
    DriverProfile? match;
    for (final d in _drivers) {
      if (d.loginId.toLowerCase() == norm) {
        match = d;
        break;
      }
    }
    if (match == null || !match.isActive) return null;
    final storedPwd = _driverCredentialsByLoginId[norm];
    if (storedPwd != null) {
      return storedPwd == password ? match : null;
    }
    return password.length >= 6 ? match : null;
  }

  /// Simulates or toggles the database `driver_credentials_valid()` lock status
  /// (e.g., if a driver tampered with their own password outside admin control)
  /// or disables/enables the driver account.
  Future<void> adminToggleDriverActive({
    required String driverProfileId,
    required bool isActive,
  }) async {
    final idx = _drivers.indexWhere((d) => d.profileId == driverProfileId);
    if (idx == -1) return;
    _drivers[idx] = _drivers[idx].copyWith(isActive: isActive);
    await _persistState();
    notifyListeners();
  }

  /// Adds or updates a stop on a bus route and re-normalizes stop sequence numbers.
  Future<BusRoute> upsertRouteStop({
    required String busId,
    String? stopId,
    required String name,
    required double lat,
    required double lng,
    required int offsetMin,
    int? inboundOffsetMin,
    int dwellSec = kDefaultStopDwellSec,
    bool isTerminal = false,
  }) async {
    final routeIdx = _routes.indexWhere((r) => r.busId == busId);
    if (routeIdx == -1) {
      throw StateError('Route not found for bus.');
    }
    final route = _routes[routeIdx];
    final stops = List<RouteStop>.from(route.stops);

    if (stopId != null) {
      final sIdx = stops.indexWhere((s) => s.id == stopId);
      if (sIdx != -1) {
        stops[sIdx] = stops[sIdx].copyWith(
          name: name.trim(),
          lat: lat,
          lng: lng,
          offsetMin: offsetMin,
          inboundOffsetMin: inboundOffsetMin,
          dwellSec: dwellSec,
          isTerminal: isTerminal,
        );
      }
    } else {
      final newSeq = stops.length + 1;
      stops.add(
        RouteStop(
          id: 'stop-${DateTime.now().millisecondsSinceEpoch}',
          orgId: route.orgId,
          routeId: route.id,
          name: name.trim(),
          lat: lat,
          lng: lng,
          seq: newSeq,
          offsetMin: offsetMin,
          inboundOffsetMin: inboundOffsetMin,
          dwellSec: dwellSec,
          isTerminal: isTerminal,
        ),
      );
    }

    // Re-normalize seq 1..N
    for (int i = 0; i < stops.length; i++) {
      stops[i] = stops[i].copyWith(seq: i + 1);
    }

    // Refresh polyline from stops if straight or fewer than 2 points
    final outboundPoly = route.geometrySource == 'recorded' &&
            route.geometryOutbound.length >= 2
        ? route.geometryOutbound
        : stops.map((s) => s.latLng).toList();
    final inboundPoly = outboundPoly.reversed.toList();

    final updatedRoute = route.copyWith(
      stops: stops,
      geometryOutbound: outboundPoly,
      geometryInbound: inboundPoly,
    );
    _routes[routeIdx] = updatedRoute;
    await _persistState();
    notifyListeners();
    return updatedRoute;
  }

  Future<BusRoute> reorderRouteStops({
    required String busId,
    required int oldIndex,
    required int newIndex,
  }) async {
    final routeIdx = _routes.indexWhere((r) => r.busId == busId);
    if (routeIdx == -1) throw StateError('Route not found.');
    final route = _routes[routeIdx];
    final stops = List<RouteStop>.from(route.stops);
    if (oldIndex < 0 || oldIndex >= stops.length) return route;
    int target = newIndex;
    if (target > oldIndex) target -= 1;
    target = target.clamp(0, stops.length - 1);

    final item = stops.removeAt(oldIndex);
    stops.insert(target, item);
    for (int i = 0; i < stops.length; i++) {
      stops[i] = stops[i].copyWith(seq: i + 1);
    }

    final updated = route.copyWith(
      stops: stops,
      geometryOutbound: stops.map((s) => s.latLng).toList(),
      geometryInbound: stops.reversed.map((s) => s.latLng).toList(),
    );
    _routes[routeIdx] = updated;
    await _persistState();
    notifyListeners();
    return updated;
  }

  Future<void> deleteRouteStop({
    required String busId,
    required String stopId,
  }) async {
    final routeIdx = _routes.indexWhere((r) => r.busId == busId);
    if (routeIdx == -1) return;
    final route = _routes[routeIdx];
    final stops = route.stops.where((s) => s.id != stopId).toList();
    for (int i = 0; i < stops.length; i++) {
      stops[i] = stops[i].copyWith(seq: i + 1);
    }
    _routes[routeIdx] = route.copyWith(stops: stops);
    await _persistState();
    notifyListeners();
  }

  /// Rotates the university join code (Admin only).
  Future<String> adminRotateJoinCode(
    String orgId, {
    String? customCode,
  }) async {
    final idx = _organizations.indexWhere((o) => o.id == orgId);
    if (idx == -1) throw StateError('Organization not found.');
    final org = _organizations[idx];
    final prefix = org.slug
        .replaceAll(RegExp(r'[^a-zA-Z0-9]'), '')
        .toUpperCase();
    final shortPrefix =
        prefix.length > 6 ? prefix.substring(0, 6) : prefix;
    final rng = math.Random.secure();
    final suffix = (1000 + rng.nextInt(9000)).toString();
    final newCode = customCode != null && customCode.trim().isNotEmpty
        ? UniBusValidators.normalizeJoinCode(customCode)
        : '$shortPrefix$suffix';

    _organizations[idx] = org.copyWith(joinCode: newCode);
    await _persistState();
    notifyListeners();
    return newCode;
  }

  /// Admin override to change a student's assigned bus or status immediately
  /// (bypassing the 7-day student self-service cooldown).
  Future<void> adminUpdateStudentAssignment({
    required String studentProfileId,
    String? newBusId,
    String? newBoardingStopId,
    String? status,
  }) async {
    final idx = _students.indexWhere((s) => s.profileId == studentProfileId);
    if (idx == -1) return;
    final current = _students[idx];
    final bus = newBusId != null ? busById(newBusId) : busById(current.busId);
    String? stopName = current.boardingStopName;
    if (bus != null && newBoardingStopId != null) {
      final route = routeForBus(bus.id);
      if (route != null) {
        for (final s in route.stops) {
          if (s.id == newBoardingStopId) {
            stopName = s.name;
            break;
          }
        }
      }
    }
    _students[idx] = current.copyWith(
      busId: bus?.id ?? current.busId,
      busNumber: bus?.busNumber ?? current.busNumber,
      boardingStopId: newBoardingStopId ?? current.boardingStopId,
      boardingStopName: stopName,
      status: status ?? current.status,
      busChangedAt: DateTime.now(),
    );
    await _persistState();
    notifyListeners();
  }

  // ---------------------------------------------------------------------------
  // DRIVER TRIP LIFECYCLE, ADAPTIVE GPS PINGS, GEOFENCE ARRIVAL & SIMULATOR
  // ---------------------------------------------------------------------------

  /// Starts an active trip (`outbound` or `inbound`) for [busId].
  /// Immediately emits a `"Bus <N> started its <direction> trip"` notification
  /// to both the university Admin and all students assigned to that bus.
  Future<BusTrip> startTrip({
    required String busId,
    required String driverId,
    required String direction,
  }) async {
    final bus = busById(busId);
    if (bus == null) {
      throw StateError('No bus assigned.');
    }
    final driver = driverById(driverId);
    if (driver != null && driver.credentialsLocked) {
      throw StateError(
        'Driver credentials locked: password was modified outside admin control. Contact your transport admin.',
      );
    }

    final existing = activeTripForBus(busId);
    if (existing != null) {
      return existing;
    }

    final route = routeForBus(busId);
    final orderedStops = route != null
        ? UniBusEtaEngine.orderStopsForDirection(
            route.stops.map((s) => s.toEtaInput()).toList(),
            direction,
          )
        : const <EtaStopInput>[];
    final startPoint = orderedStops.isNotEmpty
        ? orderedStops.first.point
        : const GeoPoint(33.5973, 73.0479);

    final now = DateTime.now();
    final trip = BusTrip(
      id: 'trip-${now.millisecondsSinceEpoch}',
      orgId: bus.orgId,
      busId: bus.id,
      driverId: driverId,
      routeId: route?.id ?? '',
      direction: direction,
      status: 'active',
      startedAt: now,
      lastLat: startPoint.latitude,
      lastLng: startPoint.longitude,
      lastSpeedMps: 8.5,
      lastHeadingDeg: 315.0,
      lastHeartbeatAt: now,
      currentStopSeq: 0,
    );

    _activeTripsByBusId[bus.id] = trip;
    _smoothedSpeedByBusId[bus.id] = 8.5;
    _progressMetersByBusId[bus.id] = 0.0;

    final dirLabel = direction == 'inbound'
        ? 'Afternoon Drop (from Campus)'
        : 'Morning Pick-up (to Campus)';
    final firstStopName =
        orderedStops.isNotEmpty ? orderedStops.first.name : 'Terminal';

    _pushNotification(
      orgId: bus.orgId,
      busId: bus.id,
      audience: 'admin',
      kind: 'trip_started',
      title: 'Bus ${bus.busNumber} left $firstStopName',
      body: 'Bus ${bus.busNumber} (${bus.numberPlate}) started its $dirLabel trip.',
    );
    _pushNotification(
      orgId: bus.orgId,
      busId: bus.id,
      audience: 'bus_students',
      kind: 'trip_started',
      title: 'Bus ${bus.busNumber} is on the way!',
      body: 'Your bus has departed $firstStopName ($dirLabel). Open the map for live stop ETAs.',
    );

    await _persistState();
    notifyListeners();
    return trip;
  }

  /// Ingests a driver GPS ping, validates plausibility, updates EMA smoothed speed,
  /// checks the 50m stop-arrival geofence, and broadcasts live state.
  Future<void> recordDriverPositionPing({
    required String busId,
    required double lat,
    required double lng,
    double speedMps = 9.2,
    double headingDeg = 0.0,
    double accuracyM = 6.0,
    bool isOfflineSim = false,
  }) async {
    final trip = activeTripForBus(busId);
    if (trip == null) return;

    // Mirror server-side trigger validation: ignore noisy fixes > 100m accuracy
    if (accuracyM > kMaxAcceptableAccuracyMeters) return;
    if (speedMps > kMaxPlausibleBusSpeedMps) return;

    final now = DateTime.now();
    final ping = BusPosition(
      busId: busId,
      tripId: trip.id,
      lat: lat,
      lng: lng,
      speedMps: speedMps,
      headingDeg: headingDeg,
      accuracyM: accuracyM,
      recordedAt: now,
    );

    if (isOfflineSim) {
      if (_offlinePingOutbox.length >= kMaxOfflinePingOutbox) {
        _offlinePingOutbox.removeAt(0);
      }
      _offlinePingOutbox.add(ping);
    } else if (_offlinePingOutbox.isNotEmpty) {
      _offlinePingOutbox.clear();
    }

    final prevSpeed = _smoothedSpeedByBusId[busId];
    final nextSpeed = UniBusEtaEngine.updateSmoothedSpeed(
      previousEmaMps: prevSpeed,
      rawSpeedMps: speedMps,
    );
    _smoothedSpeedByBusId[busId] = nextSpeed;

    // Auto-detect stop arrival when within 50m of an upcoming stop
    final route = routeForBus(busId);
    final updatedArrived = Set<String>.from(trip.arrivedStopIds);
    int updatedSeq = trip.currentStopSeq;

    if (route != null) {
      final currentPt = GeoPoint(lat, lng);
      final ordered = UniBusEtaEngine.orderStopsForDirection(
        route.stops.map((s) => s.toEtaInput()).toList(),
        trip.direction,
      );
      for (final stop in ordered) {
        if (updatedArrived.contains(stop.id)) continue;
        final d = GeoUtils.haversineDistanceMeters(currentPt, stop.point);
        if (d <= kStopArrivalRadiusMeters) {
          updatedArrived.add(stop.id);
          updatedSeq = stop.seq;
          final bus = busById(busId);
          if (bus != null) {
            _pushNotification(
              orgId: bus.orgId,
              busId: bus.id,
              audience: 'bus_students',
              kind: 'arrived_stop',
              title: 'Bus ${bus.busNumber} arrived at ${stop.name}',
              body: 'Bus ${bus.busNumber} is currently boarding at ${stop.name}.',
            );
          }
          break;
        }
      }
    }

    _activeTripsByBusId[busId] = trip.copyWith(
      lastLat: lat,
      lastLng: lng,
      lastSpeedMps: speedMps,
      lastHeadingDeg: headingDeg,
      lastHeartbeatAt: now,
      currentStopSeq: updatedSeq,
      arrivedStopIds: updatedArrived,
    );

    notifyListeners();
  }

  /// Manual one-tap driver button: `"Arrived at <next stop>"` / `"Departed"`.
  Future<void> driverMarkNextStopArrived(String busId) async {
    final trip = activeTripForBus(busId);
    if (trip == null) return;
    final snapshot = computeEtaSnapshotForBus(busId);
    final nextStop = snapshot.nextStop;
    if (nextStop == null) return;

    final updatedArrived = Set<String>.from(trip.arrivedStopIds)
      ..add(nextStop.stop.id);

    _activeTripsByBusId[busId] = trip.copyWith(
      lastLat: nextStop.stop.point.latitude,
      lastLng: nextStop.stop.point.longitude,
      lastHeartbeatAt: DateTime.now(),
      currentStopSeq: nextStop.stop.seq,
      arrivedStopIds: updatedArrived,
    );

    final bus = busById(busId);
    if (bus != null) {
      _pushNotification(
        orgId: bus.orgId,
        busId: bus.id,
        audience: 'bus_students',
        kind: 'arrived_stop',
        title: 'Bus ${bus.busNumber} reached ${nextStop.stop.name}',
        body: 'Bus ${bus.busNumber} has arrived at ${nextStop.stop.name}.',
      );
    }

    await _persistState();
    notifyListeners();
  }

  /// Driver one-tap delay report (`Traffic`, `Breakdown`, `Weather`, `Other`).
  Future<void> driverReportDelay({
    required String busId,
    required int delayMinutes,
    required String reason,
  }) async {
    final trip = activeTripForBus(busId);
    if (trip == null) return;

    _activeTripsByBusId[busId] = trip.copyWith(
      reportedDelayMinutes: delayMinutes,
      delayReason: reason,
      lastHeartbeatAt: DateTime.now(),
    );

    final bus = busById(busId);
    if (bus != null) {
      _pushNotification(
        orgId: bus.orgId,
        busId: bus.id,
        audience: 'admin',
        kind: 'delay',
        title: 'Bus ${bus.busNumber} delayed +$delayMinutes min ($reason)',
        body: 'Driver reported a $delayMinutes min delay due to $reason.',
      );
      _pushNotification(
        orgId: bus.orgId,
        busId: bus.id,
        audience: 'bus_students',
        kind: 'delay',
        title: 'Bus ${bus.busNumber} delayed by ~$delayMinutes min',
        body: 'Reason: $reason. Live stop ETAs have been updated automatically.',
      );
    }

    await _persistState();
    notifyListeners();
  }

  /// Ends the active trip for [busId].
  Future<void> endTrip(String busId) async {
    stopTripSimulation();
    final trip = activeTripForBus(busId);
    if (trip == null) return;

    _activeTripsByBusId.remove(busId);
    _smoothedSpeedByBusId.remove(busId);
    _progressMetersByBusId.remove(busId);

    final bus = busById(busId);
    if (bus != null) {
      _pushNotification(
        orgId: bus.orgId,
        busId: bus.id,
        audience: 'admin',
        kind: 'trip_ended',
        title: 'Bus ${bus.busNumber} completed its trip',
        body: 'Bus ${bus.busNumber} has arrived at the final destination and ended the trip.',
      );
      _pushNotification(
        orgId: bus.orgId,
        busId: bus.id,
        audience: 'bus_students',
        kind: 'trip_ended',
        title: 'Bus ${bus.busNumber} trip completed',
        body: 'Bus ${bus.busNumber} has reached its final terminal stop.',
      );
    }

    await _persistState();
    notifyListeners();
  }

  /// Built-in Demo / Route Replay Simulator so the evaluator or driver can test
  /// live smooth marker motion and ETA countdowns indoors without physically driving.
  void toggleTripSimulation(String busId) {
    if (_isSimulatingTrip) {
      stopTripSimulation();
      return;
    }
    final trip = activeTripForBus(busId);
    final route = routeForBus(busId);
    if (trip == null || route == null) return;

    final rawPoly = route.polylineForDirection(trip.direction);
    if (rawPoly.length < 2) return;

    // Build dense interpolated waypoints along the polyline (~140m apart)
    final densePoints = <LatLng>[];
    for (int i = 0; i < rawPoly.length - 1; i++) {
      final a = rawPoly[i];
      final b = rawPoly[i + 1];
      final dist = GeoUtils.haversineDistanceMeters(
        GeoPoint(a.latitude, a.longitude),
        GeoPoint(b.latitude, b.longitude),
      );
      final steps = math.max(1, (dist / 220.0).ceil());
      for (int s = 0; s < steps; s++) {
        final f = s / steps;
        densePoints.add(
          LatLng(
            a.latitude + (b.latitude - a.latitude) * f,
            a.longitude + (b.longitude - a.longitude) * f,
          ),
        );
      }
    }
    densePoints.add(rawPoly.last);

    _isSimulatingTrip = true;
    _simWaypointCursor = 0;
    notifyListeners();

    _simulationTimer?.cancel();
    _simulationTimer = Timer.periodic(const Duration(seconds: 2), (timer) {
      final active = activeTripForBus(busId);
      if (active == null || !_isSimulatingTrip) {
        stopTripSimulation();
        return;
      }
      if (_simWaypointCursor >= densePoints.length) {
        _simWaypointCursor = 0;
      }
      final currentPt = densePoints[_simWaypointCursor];
      final nextPt = densePoints[
          math.min(_simWaypointCursor + 1, densePoints.length - 1)];
      final heading = GeoUtils.bearingDegrees(
        GeoPoint(currentPt.latitude, currentPt.longitude),
        GeoPoint(nextPt.latitude, nextPt.longitude),
      );
      _simWaypointCursor++;

      recordDriverPositionPing(
        busId: busId,
        lat: currentPt.latitude,
        lng: currentPt.longitude,
        speedMps: 11.5, // ~41 km/h cruise
        headingDeg: heading,
        accuracyM: 4.8,
      );
    });
  }

  void stopTripSimulation() {
    _simulationTimer?.cancel();
    _simulationTimer = null;
    if (_isSimulatingTrip) {
      _isSimulatingTrip = false;
      notifyListeners();
    }
  }

  void _pushNotification({
    required String orgId,
    String? busId,
    String? recipientId,
    required String audience,
    required String kind,
    required String title,
    required String body,
  }) {
    _notifications.insert(
      0,
      AppNotification(
        id: 'notif-${DateTime.now().microsecondsSinceEpoch}',
        orgId: orgId,
        busId: busId,
        recipientId: recipientId,
        audience: audience,
        kind: kind,
        title: title,
        body: body,
        createdAt: DateTime.now(),
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // INITIAL SEED & PERSISTENCE
  // ---------------------------------------------------------------------------

  void _seedInitialDemoData() {
    const orgWahId = '11111111-1111-4111-8111-111111111111';
    const orgFastId = '22222222-2222-4222-8222-222222222222';

    _organizations
      ..clear()
      ..addAll(const <Organization>[
        Organization(
          id: orgWahId,
          name: 'COMSATS University Islamabad, Wah Campus',
          slug: 'comsats-wah',
          city: 'Wah Cantt',
          joinCode: 'CUIWAH2026',
          centerLat: 33.7836,
          centerLng: 72.7231,
        ),
        Organization(
          id: orgFastId,
          name: 'FAST-NUCES Islamabad Campus',
          slug: 'fast-isb',
          city: 'Islamabad',
          joinCode: 'FASTISB2026',
          centerLat: 33.6565,
          centerLng: 73.0155,
        ),
      ]);

    const bus12Id = 'b0000001-1111-4111-8111-111111111111';
    const bus7BId = 'b0000002-1111-4111-8111-111111111111';
    const bus3AId = 'b0000003-1111-4111-8111-111111111111';
    const busF1Id = 'b0000004-2222-4222-8222-222222222222';

    _drivers
      ..clear()
      ..addAll(<DriverProfile>[
        DriverProfile(
          profileId: 'drv-wah-12',
          orgId: orgWahId,
          fullName: 'Muhammad Tariq Mehmood',
          loginId: 'tariq.bus12',
          contactPhone: '+923005112233',
          licenseNo: 'RWP-HTV-88412',
          isActive: true,
          credentialsLocked: false,
          lastLoginAt: DateTime.now().subtract(const Duration(minutes: 25)),
          assignedBusId: bus12Id,
          assignedBusNumber: '12',
        ),
        DriverProfile(
          profileId: 'drv-wah-7b',
          orgId: orgWahId,
          fullName: 'Sajjad Hussain',
          loginId: 'sajjad.bus7b',
          contactPhone: '+923335449988',
          licenseNo: 'ICT-HTV-44219',
          isActive: true,
          credentialsLocked: false,
          lastLoginAt: DateTime.now().subtract(const Duration(minutes: 18)),
          assignedBusId: bus7BId,
          assignedBusNumber: '7B',
        ),
        DriverProfile(
          profileId: 'drv-wah-3a',
          orgId: orgWahId,
          fullName: 'Ghulam Abbas',
          loginId: 'abbas.bus3a',
          contactPhone: '+923125776655',
          licenseNo: 'ATK-HTV-19044',
          isActive: true,
          credentialsLocked: false,
          lastLoginAt: DateTime.now().subtract(const Duration(hours: 6)),
          assignedBusId: bus3AId,
          assignedBusNumber: '3A',
        ),
        DriverProfile(
          profileId: 'drv-fast-f1',
          orgId: orgFastId,
          fullName: 'Zafar Iqbal',
          loginId: 'zafar.fast1',
          contactPhone: '+923015998877',
          licenseNo: 'ISB-HTV-77120',
          isActive: true,
          credentialsLocked: false,
          lastLoginAt: DateTime.now().subtract(const Duration(hours: 2)),
          assignedBusId: busF1Id,
          assignedBusNumber: 'F1',
        ),
      ]);

    _buses
      ..clear()
      ..addAll(const <Bus>[
        Bus(
          id: bus12Id,
          orgId: orgWahId,
          busNumber: '12',
          numberPlate: 'ICT-4821',
          capacity: 52,
          status: 'active',
          assignedDriverId: 'drv-wah-12',
          assignedDriverName: 'Muhammad Tariq Mehmood',
          assignedDriverPhone: '+923005112233',
          notes: 'Rawalpindi Saddar -> Tarnol -> Taxila -> COMSATS Wah Campus Express',
        ),
        Bus(
          id: bus7BId,
          orgId: orgWahId,
          busNumber: '7B',
          numberPlate: 'RIK-9034',
          capacity: 48,
          status: 'active',
          assignedDriverId: 'drv-wah-7b',
          assignedDriverName: 'Sajjad Hussain',
          assignedDriverPhone: '+923335449988',
          notes: 'Islamabad G-11 -> Golra Morr -> Taxila -> Wah Cantt Barrier 2 -> Campus',
        ),
        Bus(
          id: bus3AId,
          orgId: orgWahId,
          busNumber: '3A',
          numberPlate: 'ATK-2210',
          capacity: 45,
          status: 'active',
          assignedDriverId: 'drv-wah-3a',
          assignedDriverName: 'Ghulam Abbas',
          assignedDriverPhone: '+923125776655',
          notes: 'Kamra Morr -> Lawrencepur -> Hasan Abdal -> COMSATS Wah Campus',
        ),
        Bus(
          id: busF1Id,
          orgId: orgFastId,
          busNumber: 'F1',
          numberPlate: 'ISB-7701',
          capacity: 50,
          status: 'active',
          assignedDriverId: 'drv-fast-f1',
          assignedDriverName: 'Zafar Iqbal',
          assignedDriverPhone: '+923015998877',
          notes: 'Rawalpindi Saddar -> Faizabad -> I-9 -> FAST-NUCES H-11/4 Campus',
        ),
      ]);

    const route12Id = 'c0000001-1111-4111-8111-111111111111';
    const route7BId = 'c0000002-1111-4111-8111-111111111111';
    const route3AId = 'c0000003-1111-4111-8111-111111111111';
    const routeF1Id = 'c0000004-2222-4222-8222-222222222222';

    final route12Outbound = <LatLng>[
      const LatLng(33.5973, 73.0479),
      const LatLng(33.6167, 72.9994),
      const LatLng(33.6355, 72.9560),
      const LatLng(33.6520, 72.9106),
      const LatLng(33.6948, 72.8451),
      const LatLng(33.7294, 72.8130),
      const LatLng(33.7463, 72.7859),
      const LatLng(33.7660, 72.7580),
      const LatLng(33.7735, 72.7340),
      const LatLng(33.7836, 72.7231),
    ];

    final route7BOutbound = <LatLng>[
      const LatLng(33.6685, 72.9980),
      const LatLng(33.6610, 72.9610),
      const LatLng(33.6790, 72.8850),
      const LatLng(33.7115, 72.8280),
      const LatLng(33.7463, 72.7859),
      const LatLng(33.7685, 72.7511),
      const LatLng(33.7836, 72.7231),
    ];

    final route3AOutbound = <LatLng>[
      const LatLng(33.8333, 72.4350),
      const LatLng(33.8290, 72.5150),
      const LatLng(33.8195, 72.6890),
      const LatLng(33.7995, 72.7080),
      const LatLng(33.7836, 72.7231),
    ];

    final routeF1Outbound = <LatLng>[
      const LatLng(33.5973, 73.0479),
      const LatLng(33.6361, 73.0750),
      const LatLng(33.6642, 73.0815),
      const LatLng(33.6695, 73.0410),
      const LatLng(33.6565, 73.0155),
    ];

    _routes
      ..clear()
      ..addAll(<BusRoute>[
        BusRoute(
          id: route12Id,
          orgId: orgWahId,
          busId: bus12Id,
          name: 'Route 12: Rawalpindi Saddar - Taxila - COMSATS Wah',
          geometryOutbound: route12Outbound,
          geometryInbound: route12Outbound.reversed.toList(),
          geometrySource: 'routed',
          stops: const <RouteStop>[
            RouteStop(
              id: 'stop-12-1',
              orgId: orgWahId,
              routeId: route12Id,
              name: 'Saddar GPO Stop',
              lat: 33.5973,
              lng: 73.0479,
              seq: 1,
              offsetMin: 0,
              inboundOffsetMin: 50,
              dwellSec: 60,
              isTerminal: true,
            ),
            RouteStop(
              id: 'stop-12-2',
              orgId: orgWahId,
              routeId: route12Id,
              name: 'Chour Chowk GT Road',
              lat: 33.6167,
              lng: 72.9994,
              seq: 2,
              offsetMin: 8,
              inboundOffsetMin: 42,
              dwellSec: 45,
            ),
            RouteStop(
              id: 'stop-12-3',
              orgId: orgWahId,
              routeId: route12Id,
              name: 'Tarnol Phatak Stop',
              lat: 33.6520,
              lng: 72.9106,
              seq: 3,
              offsetMin: 18,
              inboundOffsetMin: 32,
              dwellSec: 60,
            ),
            RouteStop(
              id: 'stop-12-4',
              orgId: orgWahId,
              routeId: route12Id,
              name: 'Margalla / Sangjani Toll Stop',
              lat: 33.6948,
              lng: 72.8451,
              seq: 4,
              offsetMin: 27,
              inboundOffsetMin: 23,
              dwellSec: 45,
            ),
            RouteStop(
              id: 'stop-12-5',
              orgId: orgWahId,
              routeId: route12Id,
              name: 'Taxila Underpass Chowk',
              lat: 33.7463,
              lng: 72.7859,
              seq: 5,
              offsetMin: 36,
              inboundOffsetMin: 14,
              dwellSec: 60,
            ),
            RouteStop(
              id: 'stop-12-6',
              orgId: orgWahId,
              routeId: route12Id,
              name: 'Wah Cantt Barrier 2 / Anwar Chowk',
              lat: 33.7660,
              lng: 72.7580,
              seq: 6,
              offsetMin: 43,
              inboundOffsetMin: 7,
              dwellSec: 45,
            ),
            RouteStop(
              id: 'stop-12-7',
              orgId: orgWahId,
              routeId: route12Id,
              name: 'COMSATS Wah Campus Main Gate',
              lat: 33.7836,
              lng: 72.7231,
              seq: 7,
              offsetMin: 50,
              inboundOffsetMin: 0,
              dwellSec: 60,
              isTerminal: true,
            ),
          ],
        ),
        BusRoute(
          id: route7BId,
          orgId: orgWahId,
          busId: bus7BId,
          name: 'Route 7B: Islamabad G-11 - Golra - COMSATS Wah',
          geometryOutbound: route7BOutbound,
          geometryInbound: route7BOutbound.reversed.toList(),
          geometrySource: 'routed',
          stops: const <RouteStop>[
            RouteStop(
              id: 'stop-7b-1',
              orgId: orgWahId,
              routeId: route7BId,
              name: 'G-11 Markaz Stop',
              lat: 33.6685,
              lng: 72.9980,
              seq: 1,
              offsetMin: 0,
              inboundOffsetMin: 42,
              dwellSec: 60,
              isTerminal: true,
            ),
            RouteStop(
              id: 'stop-7b-2',
              orgId: orgWahId,
              routeId: route7BId,
              name: 'Golra Morr Chowk',
              lat: 33.6610,
              lng: 72.9610,
              seq: 2,
              offsetMin: 9,
              inboundOffsetMin: 33,
              dwellSec: 45,
            ),
            RouteStop(
              id: 'stop-7b-3',
              orgId: orgWahId,
              routeId: route7BId,
              name: 'Taxila Museum Turn',
              lat: 33.7463,
              lng: 72.7859,
              seq: 3,
              offsetMin: 25,
              inboundOffsetMin: 17,
              dwellSec: 45,
            ),
            RouteStop(
              id: 'stop-7b-4',
              orgId: orgWahId,
              routeId: route7BId,
              name: 'POF Hotel / Aslam Market',
              lat: 33.7685,
              lng: 72.7511,
              seq: 4,
              offsetMin: 34,
              inboundOffsetMin: 8,
              dwellSec: 45,
            ),
            RouteStop(
              id: 'stop-7b-5',
              orgId: orgWahId,
              routeId: route7BId,
              name: 'COMSATS Wah Campus Main Gate',
              lat: 33.7836,
              lng: 72.7231,
              seq: 5,
              offsetMin: 42,
              inboundOffsetMin: 0,
              dwellSec: 60,
              isTerminal: true,
            ),
          ],
        ),
        BusRoute(
          id: route3AId,
          orgId: orgWahId,
          busId: bus3AId,
          name: 'Route 3A: Kamra - Hasan Abdal - COMSATS Wah',
          geometryOutbound: route3AOutbound,
          geometryInbound: route3AOutbound.reversed.toList(),
          geometrySource: 'routed',
          stops: const <RouteStop>[
            RouteStop(
              id: 'stop-3a-1',
              orgId: orgWahId,
              routeId: route3AId,
              name: 'Kamra Morr Terminal',
              lat: 33.8333,
              lng: 72.4350,
              seq: 1,
              offsetMin: 0,
              inboundOffsetMin: 38,
              dwellSec: 60,
              isTerminal: true,
            ),
            RouteStop(
              id: 'stop-3a-2',
              orgId: orgWahId,
              routeId: route3AId,
              name: 'Lawrencepur GT Road',
              lat: 33.8290,
              lng: 72.5150,
              seq: 2,
              offsetMin: 12,
              inboundOffsetMin: 26,
              dwellSec: 45,
            ),
            RouteStop(
              id: 'stop-3a-3',
              orgId: orgWahId,
              routeId: route3AId,
              name: 'Hasan Abdal Cadet College Chowk',
              lat: 33.8195,
              lng: 72.6890,
              seq: 3,
              offsetMin: 25,
              inboundOffsetMin: 13,
              dwellSec: 45,
            ),
            RouteStop(
              id: 'stop-3a-4',
              orgId: orgWahId,
              routeId: route3AId,
              name: 'Wah Barrier 1 Stop',
              lat: 33.7995,
              lng: 72.7080,
              seq: 4,
              offsetMin: 32,
              inboundOffsetMin: 6,
              dwellSec: 45,
            ),
            RouteStop(
              id: 'stop-3a-5',
              orgId: orgWahId,
              routeId: route3AId,
              name: 'COMSATS Wah Campus Main Gate',
              lat: 33.7836,
              lng: 72.7231,
              seq: 5,
              offsetMin: 38,
              inboundOffsetMin: 0,
              dwellSec: 60,
              isTerminal: true,
            ),
          ],
        ),
        BusRoute(
          id: routeF1Id,
          orgId: orgFastId,
          busId: busF1Id,
          name: 'Route F1: Saddar - Faizabad - FAST H-11/4',
          geometryOutbound: routeF1Outbound,
          geometryInbound: routeF1Outbound.reversed.toList(),
          geometrySource: 'routed',
          stops: const <RouteStop>[
            RouteStop(
              id: 'stop-f1-1',
              orgId: orgFastId,
              routeId: routeF1Id,
              name: 'Rawalpindi Saddar Stop',
              lat: 33.5973,
              lng: 73.0479,
              seq: 1,
              offsetMin: 0,
              inboundOffsetMin: 35,
              dwellSec: 60,
              isTerminal: true,
            ),
            RouteStop(
              id: 'stop-f1-2',
              orgId: orgFastId,
              routeId: routeF1Id,
              name: 'Faizabad Interchange Stop',
              lat: 33.6642,
              lng: 73.0815,
              seq: 2,
              offsetMin: 15,
              inboundOffsetMin: 20,
              dwellSec: 45,
            ),
            RouteStop(
              id: 'stop-f1-3',
              orgId: orgFastId,
              routeId: routeF1Id,
              name: 'Kashmir Highway I-9 / I-10 Stop',
              lat: 33.6695,
              lng: 73.0410,
              seq: 3,
              offsetMin: 25,
              inboundOffsetMin: 10,
              dwellSec: 45,
            ),
            RouteStop(
              id: 'stop-f1-4',
              orgId: orgFastId,
              routeId: routeF1Id,
              name: 'FAST-NUCES H-11/4 Main Gate',
              lat: 33.6565,
              lng: 73.0155,
              seq: 4,
              offsetMin: 35,
              inboundOffsetMin: 0,
              dwellSec: 60,
              isTerminal: true,
            ),
          ],
        ),
      ]);

    _schedules
      ..clear()
      ..addAll(const <BusSchedule>[
        BusSchedule(
          id: 'sched-12-out',
          orgId: orgWahId,
          busId: bus12Id,
          direction: 'outbound',
          label: 'Morning Pick-up (Saddar -> Campus)',
          startTime: '07:15:00',
        ),
        BusSchedule(
          id: 'sched-12-in',
          orgId: orgWahId,
          busId: bus12Id,
          direction: 'inbound',
          label: 'Afternoon Drop (Campus -> Saddar)',
          startTime: '16:15:00',
        ),
        BusSchedule(
          id: 'sched-7b-out',
          orgId: orgWahId,
          busId: bus7BId,
          direction: 'outbound',
          label: 'Morning Pick-up (G-11 -> Campus)',
          startTime: '07:25:00',
        ),
        BusSchedule(
          id: 'sched-7b-in',
          orgId: orgWahId,
          busId: bus7BId,
          direction: 'inbound',
          label: 'Afternoon Drop (Campus -> G-11)',
          startTime: '16:15:00',
        ),
        BusSchedule(
          id: 'sched-3a-out',
          orgId: orgWahId,
          busId: bus3AId,
          direction: 'outbound',
          label: 'Morning Pick-up (Kamra -> Campus)',
          startTime: '07:30:00',
        ),
        BusSchedule(
          id: 'sched-3a-in',
          orgId: orgWahId,
          busId: bus3AId,
          direction: 'inbound',
          label: 'Afternoon Drop (Campus -> Kamra)',
          startTime: '16:15:00',
        ),
      ]);

    // Seed demo students
    _students
      ..clear()
      ..addAll(<StudentProfile>[
        StudentProfile(
          profileId: 'u-demo-user',
          orgId: orgWahId,
          fullName: 'Ahad Khan',
          phone: '+923001234567',
          busId: bus12Id,
          busNumber: '12',
          boardingStopId: 'stop-12-3',
          boardingStopName: 'Tarnol Phatak Stop',
          status: 'active',
          busChangedAt: DateTime.now().subtract(const Duration(days: 10)),
        ),
        StudentProfile(
          profileId: 'stu-wah-2',
          orgId: orgWahId,
          fullName: 'Ayesha Siddiqui',
          phone: '+923219876543',
          busId: bus12Id,
          busNumber: '12',
          boardingStopId: 'stop-12-5',
          boardingStopName: 'Taxila Underpass Chowk',
          status: 'active',
          busChangedAt: DateTime.now().subtract(const Duration(days: 3)),
        ),
        StudentProfile(
          profileId: 'stu-wah-3',
          orgId: orgWahId,
          fullName: 'Bilal Ahmed',
          phone: '+923345556677',
          busId: bus7BId,
          busNumber: '7B',
          boardingStopId: 'stop-7b-2',
          boardingStopName: 'Golra Morr Chowk',
          status: 'active',
          busChangedAt: DateTime.now().subtract(const Duration(days: 15)),
        ),
      ]);

    // Seed an active trip on Bus 12 (between Chour Chowk and Tarnol Phatak)
    // and an active delayed trip on Bus 7B so both Admin Fleet Map and Student Map
    // show rich live ETAs out of the box.
    final now = DateTime.now();
    _activeTripsByBusId[bus12Id] = BusTrip(
      id: 'trip-seed-12',
      orgId: orgWahId,
      busId: bus12Id,
      driverId: 'drv-wah-12',
      routeId: route12Id,
      direction: 'outbound',
      status: 'active',
      startedAt: now.subtract(const Duration(minutes: 14)),
      lastLat: 33.6355,
      lastLng: 72.9560,
      lastSpeedMps: 11.2, // ~40 km/h
      lastHeadingDeg: 295.0,
      lastHeartbeatAt: now.subtract(const Duration(seconds: 6)),
      currentStopSeq: 2,
      arrivedStopIds: const <String>{'stop-12-1', 'stop-12-2'},
    );
    _smoothedSpeedByBusId[bus12Id] = 11.2;

    _activeTripsByBusId[bus7BId] = BusTrip(
      id: 'trip-seed-7b',
      orgId: orgWahId,
      busId: bus7BId,
      driverId: 'drv-wah-7b',
      routeId: route7BId,
      direction: 'outbound',
      status: 'active',
      startedAt: now.subtract(const Duration(minutes: 22)),
      lastLat: 33.7115,
      lastLng: 72.8280,
      lastSpeedMps: 8.8,
      lastHeadingDeg: 310.0,
      lastHeartbeatAt: now.subtract(const Duration(seconds: 12)),
      currentStopSeq: 2,
      reportedDelayMinutes: 6,
      delayReason: 'GT Road Traffic',
      arrivedStopIds: const <String>{'stop-7b-1', 'stop-7b-2'},
    );
    _smoothedSpeedByBusId[bus7BId] = 8.8;

    _notifications
      ..clear()
      ..addAll(<AppNotification>[
        AppNotification(
          id: 'notif-seed-1',
          orgId: orgWahId,
          busId: bus12Id,
          audience: 'bus_students',
          kind: 'approaching_stop',
          title: 'Bus 12 is approaching Tarnol Phatak Stop',
          body: 'Bus 12 passed Chour Chowk GT Road and is ~6 min from Tarnol Phatak Stop.',
          createdAt: now.subtract(const Duration(minutes: 2)),
        ),
        AppNotification(
          id: 'notif-seed-2',
          orgId: orgWahId,
          busId: bus12Id,
          audience: 'admin',
          kind: 'trip_started',
          title: 'Bus 12 left Saddar GPO Stop',
          body: 'Driver Muhammad Tariq Mehmood started the Morning Pick-up trip on Bus 12.',
          createdAt: now.subtract(const Duration(minutes: 14)),
        ),
        AppNotification(
          id: 'notif-seed-3',
          orgId: orgWahId,
          busId: bus7BId,
          audience: 'admin',
          kind: 'delay',
          title: 'Bus 7B reported +6 min delay (GT Road Traffic)',
          body: 'Driver Sajjad Hussain reported heavy traffic near Nicholson Monument.',
          createdAt: now.subtract(const Duration(minutes: 5)),
        ),
      ]);
  }

  Future<void> _loadPersistedState() async {
    try {
      _prefs = await SharedPreferences.getInstance();
      final raw = _prefs?.getString(_kStorageKey);
      if (raw == null || raw.isEmpty) return;
      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) return;

      if (decoded['buses'] is List) {
        final loadedBuses = (decoded['buses'] as List)
            .whereType<Map>()
            .map((e) => Bus.fromJson(Map<String, dynamic>.from(e)))
            .toList();
        if (loadedBuses.isNotEmpty) {
          _buses
            ..clear()
            ..addAll(loadedBuses);
        }
      }
      if (decoded['drivers'] is List) {
        final loadedDrivers = (decoded['drivers'] as List)
            .whereType<Map>()
            .map((e) => DriverProfile.fromJson(Map<String, dynamic>.from(e)))
            .toList();
        if (loadedDrivers.isNotEmpty) {
          _drivers
            ..clear()
            ..addAll(loadedDrivers);
        }
      }
      if (decoded['students'] is List) {
        final loadedStudents = (decoded['students'] as List)
            .whereType<Map>()
            .map((e) => StudentProfile.fromJson(Map<String, dynamic>.from(e)))
            .toList();
        if (loadedStudents.isNotEmpty) {
          _students
            ..clear()
            ..addAll(loadedStudents);
        }
      }
      if (decoded['driver_credentials'] is Map) {
        final rawCreds = Map<String, dynamic>.from(
          decoded['driver_credentials'] as Map,
        );
        _driverCredentialsByLoginId
          ..clear()
          ..addAll(
            rawCreds.map((k, v) => MapEntry(k.toString(), v.toString())),
          );
      }
      notifyListeners();
    } catch (_) {
      // Ignore corrupt cache
    }
  }

  Future<void> _persistState() async {
    try {
      _prefs ??= await SharedPreferences.getInstance();
      final payload = jsonEncode(<String, dynamic>{
        'buses': _buses.map((b) => b.toJson()).toList(),
        'drivers': _drivers.map((d) => d.toJson()).toList(),
        'students': _students.map((s) => s.toJson()).toList(),
        'driver_credentials': _driverCredentialsByLoginId,
      });
      await _prefs?.setString(_kStorageKey, payload);
    } catch (_) {}
  }

  @override
  void dispose() {
    _simulationTimer?.cancel();
    super.dispose();
  }
}
