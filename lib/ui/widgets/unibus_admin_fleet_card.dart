import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/eta/eta_engine.dart';
import '../../state/controllers.dart';
import '../theme/campus_theme.dart';
import 'unibus_map_screens.dart';

/// Admin Live Fleet Map + Buses, Drivers, Routes/Stops, Schedules & Students
/// Management Card embedded at the top of the Admin Dashboard.
///
/// Features:
/// - **Simultaneous Multi-Bus Routes**: When "All" is selected, renders the route
///   polylines and stop markers of ALL buses in the university simultaneously
///   in distinct vivid colors.
/// - **Tap-to-Open Full Screen Map**: Tapping anywhere on the map or the
///   "Full Screen Map" button opens `FullScreenBusMapScreen`.
/// - **Full Bus CRUD**: Add, Edit (number, plate, capacity, status, driver, notes),
///   and Remove/Delete any bus.
/// - **Full Driver CRUD**: Create, Edit (name, login ID, contact phone, license,
///   assigned bus), Reset Password, Disable/Enable, and Remove/Delete any driver.
class AdminLiveFleetDashboardCard extends StatelessWidget {
  const AdminLiveFleetDashboardCard({super.key});

  static const List<Color> _routePalette = <Color>[
    CampusColors.amethyst,
    Color(0xFF0EA5E9),
    Color(0xFF10B981),
    Color(0xFFF59E0B),
    Color(0xFFEC4899),
    Color(0xFF6366F1),
  ];

  static void showAddOrEditBusSheet(BuildContext context, {Bus? existing}) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
      ),
      builder: (ctx) => _AdminBusFormSheet(existing: existing),
    );
  }

  static void showCreateOrEditDriverSheet(
    BuildContext context, {
    DriverProfile? existing,
  }) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
      ),
      builder: (ctx) => _AdminCreateDriverSheet(existing: existing),
    );
  }

  static void showManageFleetDriversAndRosterSheet(
    BuildContext context, {
    int initialTab = 0,
  }) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
      ),
      builder: (ctx) =>
          _AdminFleetBusesDriversAndStudentsSheet(initialTab: initialTab),
    );
  }

  static void showOneTimeDriverCredentialsDialog(
    BuildContext context, {
    required DriverProfile driver,
    required String password,
    required String universityName,
  }) {
    showDialog<void>(
      context: context,
      builder: (ctx) {
        final shareText =
            'UniBus Driver Credentials ($universityName)\n'
            'Driver: ${driver.fullName}\n'
            'Login ID: ${driver.loginId}\n'
            'Password: $password\n'
            'Sign in via the "Driver" tab in the UniBus app.';

        return AlertDialog(
          key: const Key('admin_driver_credentials_dialog'),
          title: const Row(
            children: <Widget>[
              Icon(Icons.key_rounded, color: CampusColors.amethyst),
              SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Driver Credentials (Ready to Sign In)',
                  style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
                ),
              ),
            ],
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              const Text(
                'These credentials are now active immediately on the Driver sign-in tab. Copy or share them via WhatsApp:',
                style: TextStyle(fontSize: 12.5, color: CampusColors.blueSlate),
              ),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: CampusColors.lavenderVeil.withValues(alpha: 0.55),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: SelectableText(
                  'Login ID: ${driver.loginId}\nPassword: $password',
                  key: const Key('driver_one_time_credentials_text'),
                  style: const TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w800,
                    color: CampusColors.spaceIndigo,
                  ),
                ),
              ),
            ],
          ),
          actions: <Widget>[
            TextButton.icon(
              onPressed: () {
                Clipboard.setData(ClipboardData(text: shareText));
                ScaffoldMessenger.of(ctx).showSnackBar(
                  const SnackBar(content: Text('Driver credentials copied!')),
                );
              },
              icon: const Icon(Icons.copy_rounded, size: 17),
              label: const Text('Copy'),
            ),
            FilledButton.icon(
              onPressed: () async {
                final digits =
                    driver.contactPhone.replaceAll(RegExp(r'[^0-9]'), '');
                final uri = Uri.parse(
                  'https://wa.me/$digits?text=${Uri.encodeComponent(shareText)}',
                );
                try {
                  await launchUrl(uri, mode: LaunchMode.externalApplication);
                } catch (_) {}
              },
              icon: const Icon(Icons.chat_rounded, size: 17),
              label: const Text('Share via WhatsApp'),
            ),
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('Done'),
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthController>();
    final unibus = context.watch<UniBusController>();
    final orgId = auth.currentUniversityId;
    final org = unibus.organizationById(orgId);
    final allBuses = unibus.busesForOrg(orgId);
    final filteredBuses = unibus.filteredFleetBusesForOrg(orgId);
    final drivers = unibus.driversForOrg(orgId);
    final students = unibus.studentsForOrg(orgId);

    // When focusedBusId is null ("All Buses"), render ALL filtered buses & routes simultaneously!
    final focusedBus = unibus.focusedBusId != null
        ? unibus.busById(unibus.focusedBusId)
        : null;

    final busesForRoutes =
        focusedBus != null ? <Bus>[focusedBus] : filteredBuses;

    final centerLatLng = focusedBus != null
        ? LatLng(
            unibus
                .computeEtaSnapshotForBus(focusedBus.id)
                .snappedPoint
                .latitude,
            unibus
                .computeEtaSnapshotForBus(focusedBus.id)
                .snappedPoint
                .longitude,
          )
        : (org?.center ?? const LatLng(33.7463, 72.7859));

    final polylines = <Polyline>[];
    for (int i = 0; i < busesForRoutes.length; i++) {
      final b = busesForRoutes[i];
      final r = unibus.routeForBus(b.id);
      final snap = unibus.computeEtaSnapshotForBus(b.id);
      final pts = r?.polylineForDirection(snap.direction) ?? const <LatLng>[];
      if (pts.length >= 2) {
        polylines.add(
          Polyline(
            points: pts,
            strokeWidth: focusedBus != null ? 5.5 : 4.2,
            color: _routePalette[i % _routePalette.length],
          ),
        );
      }
    }

    return Container(
      key: const Key('admin_live_fleet_card'),
      margin: const EdgeInsets.fromLTRB(16, 12, 16, 8),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(24),
        boxShadow: CampusColors.cardShadow(
          isDark: Theme.of(context).brightness == Brightness.dark,
        ),
        border: Border.all(
          color: CampusColors.deepNavy.withValues(alpha: 0.22),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          // Top Fleet Bar: Live Fleet Counter + Join Code + Action Buttons
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 8,
                  runSpacing: 6,
                  children: <Widget>[
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        const Icon(
                          Icons.radar_rounded,
                          color: CampusColors.amethyst,
                          size: 20,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          'Live Fleet Map (${filteredBuses.length}/${allBuses.length} Buses)',
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ],
                    ),
                    InkWell(
                      key: const Key('admin_rotate_join_code_chip'),
                      onTap: () async {
                        final newCode =
                            await unibus.adminRotateJoinCode(orgId);
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(
                                'University Join Code rotated to $newCode',
                              ),
                            ),
                          );
                        }
                      },
                      borderRadius: BorderRadius.circular(999),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: CampusColors.lavenderVeil,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: <Widget>[
                            const Icon(
                              Icons.vpn_key_rounded,
                              size: 13,
                              color: CampusColors.spaceIndigo,
                            ),
                            const SizedBox(width: 5),
                            Text(
                              'Join Code: ${org?.joinCode ?? 'CUIWAH2026'}',
                              style: const TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w800,
                                color: CampusColors.spaceIndigo,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                // Fleet Status Filter Chips
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: <Widget>[
                      _buildFilterChip(
                        unibus,
                        FleetStatusFilter.all,
                        'All (${allBuses.length})',
                      ),
                      const SizedBox(width: 6),
                      _buildFilterChip(
                        unibus,
                        FleetStatusFilter.onTrip,
                        'On trip',
                      ),
                      const SizedBox(width: 6),
                      _buildFilterChip(
                        unibus,
                        FleetStatusFilter.delayed,
                        'Delayed',
                      ),
                      const SizedBox(width: 6),
                      _buildFilterChip(
                        unibus,
                        FleetStatusFilter.notStarted,
                        'Not started',
                      ),
                      const SizedBox(width: 6),
                      _buildFilterChip(
                        unibus,
                        FleetStatusFilter.signalLost,
                        'Signal lost',
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          // Live Fleet Map with ALL bus routes simultaneously + tap to open Full Screen
          SizedBox(
            height: 235,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(18),
              child: Stack(
                children: <Widget>[
                  FlutterMap(
                    options: MapOptions(
                      initialCenter: centerLatLng,
                      initialZoom: focusedBus != null ? 12.2 : 11.1,
                      onTap: (_, _) => FullScreenBusMapScreen.open(
                        context,
                        title:
                            '${auth.currentUniversity.name} • Live Fleet Map',
                        singleBusId: focusedBus?.id,
                      ),
                    ),
                    children: <Widget>[
                      TileLayer(
                        urlTemplate:
                            'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                        userAgentPackageName: 'io.supabase.unibus',
                      ),
                      if (polylines.isNotEmpty)
                        PolylineLayer(polylines: polylines),
                      MarkerLayer(
                        markers: List<Marker>.generate(filteredBuses.length, (i) {
                          final bus = filteredBuses[i];
                          final routeColor =
                              _routePalette[i % _routePalette.length];
                          final snap = unibus.computeEtaSnapshotForBus(bus.id);
                          final isFocused = focusedBus?.id == bus.id;
                          final pt = LatLng(
                            snap.snappedPoint.latitude,
                            snap.snappedPoint.longitude,
                          );
                          final badgeBg = switch (snap.liveState) {
                            BusLiveState.onTime => routeColor,
                            BusLiveState.delayed => CampusColors.warning,
                            BusLiveState.signalLost => CampusColors.error,
                            _ => routeColor,
                          };

                          return Marker(
                            point: pt,
                            width: 82,
                            height: 62,
                            child: GestureDetector(
                              onTap: () => unibus.setFocusedBusId(
                                isFocused ? null : bus.id,
                              ),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: <Widget>[
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 3,
                                    ),
                                    decoration: BoxDecoration(
                                      color: badgeBg,
                                      borderRadius: BorderRadius.circular(999),
                                      border: Border.all(
                                        color: Colors.white,
                                        width: isFocused ? 2.4 : 1.4,
                                      ),
                                    ),
                                    child: Text(
                                      'BUS ${bus.busNumber}',
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 10.5,
                                        fontWeight: FontWeight.w900,
                                      ),
                                    ),
                                  ),
                                  const Icon(
                                    Icons.directions_bus_filled_rounded,
                                    color: CampusColors.spaceIndigo,
                                    size: 24,
                                  ),
                                ],
                              ),
                            ),
                          );
                        }),
                      ),
                    ],
                  ),
                  Positioned(
                    right: 10,
                    bottom: 10,
                    child: FilledButton.icon(
                      key: const Key('admin_fullscreen_map_btn'),
                      onPressed: () => FullScreenBusMapScreen.open(
                        context,
                        title:
                            '${auth.currentUniversity.name} • Live Fleet Map',
                        singleBusId: focusedBus?.id,
                      ),
                      style: FilledButton.styleFrom(
                        backgroundColor: CampusColors.spaceIndigo,
                        foregroundColor: Colors.white,
                        minimumSize: const Size(125, 38),
                      ),
                      icon: const Icon(Icons.fullscreen_rounded, size: 18),
                      label: const Text(
                        'Full Screen Map',
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),

          // All-Buses vs Single-Bus Route Selector Pills + Quick Edit/Delete
          Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: <Widget>[
                      Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: ChoiceChip(
                          key: const Key('fleet_focus_all_routes'),
                          selected: focusedBus == null,
                          onSelected: (_) => unibus.setFocusedBusId(null),
                          label: Text(
                            'All Bus Routes (${filteredBuses.length})',
                          ),
                        ),
                      ),
                      ...List<Widget>.generate(filteredBuses.length, (i) {
                        final b = filteredBuses[i];
                        final selected = focusedBus?.id == b.id;
                        final snap = unibus.computeEtaSnapshotForBus(b.id);
                        return Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: ChoiceChip(
                            key: Key('fleet_focus_bus_${b.busNumber}'),
                            selected: selected,
                            onSelected: (_) => unibus.setFocusedBusId(
                              selected ? null : b.id,
                            ),
                            label: Text(
                              'Bus ${b.busNumber} • ${snap.nextStop != null ? '${snap.nextStop!.stop.name} (${snap.nextStop!.etaLabel})' : 'Idle'}',
                            ),
                          ),
                        );
                      }),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
                // Admin Fleet Quick Actions Row (+ Add Bus, + Driver Login, Edit/Remove Buses & Drivers)
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: <Widget>[
                    FilledButton.tonalIcon(
                      key: const Key('admin_add_bus_btn'),
                      onPressed: () => showAddOrEditBusSheet(context),
                      icon: const Icon(Icons.directions_bus_rounded, size: 17),
                      label: const Text('+ Add Bus'),
                    ),
                    FilledButton.tonalIcon(
                      key: const Key('admin_create_driver_btn'),
                      onPressed: () => showCreateOrEditDriverSheet(context),
                      icon: const Icon(Icons.badge_rounded, size: 17),
                      label: const Text('+ Driver Login'),
                    ),
                    OutlinedButton.icon(
                      key: const Key('admin_drivers_roster_btn'),
                      onPressed: () => showManageFleetDriversAndRosterSheet(
                        context,
                        initialTab: 0,
                      ),
                      icon: const Icon(Icons.edit_note_rounded, size: 18),
                      label: Text(
                        'Manage Buses (${allBuses.length}), Drivers (${drivers.length}) & Students (${students.length})',
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFilterChip(
    UniBusController unibus,
    FleetStatusFilter filter,
    String label,
  ) {
    final active = unibus.fleetFilter == filter;
    return ChoiceChip(
      key: Key('fleet_filter_${filter.name}'),
      label: Text(label),
      selected: active,
      onSelected: (_) => unibus.setFleetFilter(filter),
    );
  }
}

class _AdminBusFormSheet extends StatefulWidget {
  const _AdminBusFormSheet({this.existing});

  final Bus? existing;

  @override
  State<_AdminBusFormSheet> createState() => _AdminBusFormSheetState();
}

class _AdminBusFormSheetState extends State<_AdminBusFormSheet> {
  final _numCtrl = TextEditingController();
  final _plateCtrl = TextEditingController();
  final _capCtrl = TextEditingController(text: '50');
  final _notesCtrl = TextEditingController();
  String _status = 'active';
  String? _driverId;
  String? _error;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    if (e != null) {
      _numCtrl.text = e.busNumber;
      _plateCtrl.text = e.numberPlate;
      _capCtrl.text = e.capacity.toString();
      _notesCtrl.text = e.notes ?? '';
      _status = e.status;
      _driverId = e.assignedDriverId;
    }
  }

  @override
  void dispose() {
    _numCtrl.dispose();
    _plateCtrl.dispose();
    _capCtrl.dispose();
    _notesCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthController>();
    final unibus = context.watch<UniBusController>();
    final orgId = auth.currentUniversityId;
    final drivers = unibus.driversForOrg(orgId);

    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          20,
          18,
          20,
          24 + MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: <Widget>[
                  Text(
                    widget.existing == null
                        ? 'Add University Bus'
                        : 'Edit Bus ${widget.existing!.busNumber}',
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  if (widget.existing != null)
                    IconButton(
                      tooltip: 'Remove Bus',
                      onPressed: () async {
                        await unibus.deleteBus(widget.existing!.id);
                        if (context.mounted) Navigator.of(context).pop();
                      },
                      icon: const Icon(
                        Icons.delete_outline_rounded,
                        color: CampusColors.error,
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              TextField(
                key: const Key('admin_bus_number_field'),
                controller: _numCtrl,
                textCapitalization: TextCapitalization.characters,
                decoration: const InputDecoration(
                  labelText: 'Bus Number (e.g. 12, 7B, A1)',
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                key: const Key('admin_bus_plate_field'),
                controller: _plateCtrl,
                textCapitalization: TextCapitalization.characters,
                decoration: const InputDecoration(
                  labelText: 'Vehicle Number Plate (e.g. ICT-4821)',
                ),
              ),
              const SizedBox(height: 10),
              Row(
                children: <Widget>[
                  Expanded(
                    child: TextField(
                      controller: _capCtrl,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        labelText: 'Seating Capacity',
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: DropdownButtonFormField<String>(
                      initialValue: _status,
                      decoration: const InputDecoration(
                        labelText: 'Status',
                      ),
                      items: const <DropdownMenuItem<String>>[
                        DropdownMenuItem(
                          value: 'active',
                          child: Text('Active'),
                        ),
                        DropdownMenuItem(
                          value: 'maintenance',
                          child: Text('Maintenance'),
                        ),
                        DropdownMenuItem(
                          value: 'inactive',
                          child: Text('Inactive'),
                        ),
                      ],
                      onChanged: (v) {
                        if (v != null) setState(() => _status = v);
                      },
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              DropdownButtonFormField<String?>(
                initialValue: drivers.any((d) => d.profileId == _driverId)
                    ? _driverId
                    : null,
                decoration: const InputDecoration(
                  labelText: 'Assign Driver (optional)',
                ),
                items: <DropdownMenuItem<String?>>[
                  const DropdownMenuItem<String?>(
                    value: null,
                    child: Text('Unassigned'),
                  ),
                  ...drivers.map(
                    (d) => DropdownMenuItem<String?>(
                      value: d.profileId,
                      child: Text('${d.fullName} (${d.loginId})'),
                    ),
                  ),
                ],
                onChanged: (v) => setState(() => _driverId = v),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _notesCtrl,
                maxLines: 2,
                decoration: const InputDecoration(
                  labelText: 'Route / Corridor Summary Notes',
                  hintText: 'e.g. Rawalpindi Saddar -> Tarnol -> Taxila -> Campus',
                ),
              ),
              if (_error != null) ...<Widget>[
                const SizedBox(height: 10),
                Text(
                  _error!,
                  style: const TextStyle(
                    color: CampusColors.error,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
              const SizedBox(height: 16),
              FilledButton(
                key: const Key('admin_save_bus_btn'),
                onPressed: () async {
                  try {
                    await unibus.upsertBus(
                      id: widget.existing?.id,
                      orgId: orgId,
                      busNumber: _numCtrl.text,
                      numberPlate: _plateCtrl.text,
                      capacity: int.tryParse(_capCtrl.text) ?? 50,
                      status: _status,
                      assignedDriverId: _driverId,
                      notes: _notesCtrl.text,
                    );
                    if (context.mounted) Navigator.of(context).pop();
                  } catch (e) {
                    setState(
                      () => _error = e
                          .toString()
                          .replaceFirst('FormatException: ', '')
                          .replaceFirst('Bad state: ', ''),
                    );
                  }
                },
                child: Text(
                  widget.existing == null ? 'Save Bus' : 'Save Bus Changes',
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AdminCreateDriverSheet extends StatefulWidget {
  const _AdminCreateDriverSheet({this.existing});

  final DriverProfile? existing;

  @override
  State<_AdminCreateDriverSheet> createState() =>
      _AdminCreateDriverSheetState();
}

class _AdminCreateDriverSheetState extends State<_AdminCreateDriverSheet> {
  final _nameCtrl = TextEditingController();
  final _loginIdCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _licenseCtrl = TextEditingController();
  final _customPwdCtrl = TextEditingController();
  String? _assignBusId;
  String? _error;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    if (e != null) {
      _nameCtrl.text = e.fullName;
      _loginIdCtrl.text = e.loginId;
      _phoneCtrl.text = e.contactPhone;
      _licenseCtrl.text = e.licenseNo ?? '';
      _assignBusId = e.assignedBusId;
    }
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _loginIdCtrl.dispose();
    _phoneCtrl.dispose();
    _licenseCtrl.dispose();
    _customPwdCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthController>();
    final unibus = context.watch<UniBusController>();
    final orgId = auth.currentUniversityId;
    final buses = unibus.busesForOrg(orgId);
    final isEdit = widget.existing != null;

    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          20,
          18,
          20,
          24 + MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: <Widget>[
                  Expanded(
                    child: Text(
                      isEdit
                          ? 'Edit Driver (${widget.existing!.loginId})'
                          : 'Create Driver Login (Admin-Controlled)',
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  if (isEdit)
                    IconButton(
                      tooltip: 'Remove Driver',
                      onPressed: () async {
                        await unibus.deleteDriver(widget.existing!.profileId);
                        if (context.mounted) Navigator.of(context).pop();
                      },
                      icon: const Icon(
                        Icons.delete_outline_rounded,
                        color: CampusColors.error,
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 6),
              const Text(
                'Creates or updates a driver login ID and password that works immediately on the Driver sign-in tab.',
                style: TextStyle(fontSize: 12, color: CampusColors.blueSlate),
              ),
              const SizedBox(height: 12),
              TextField(
                key: const Key('admin_driver_name_field'),
                controller: _nameCtrl,
                decoration: const InputDecoration(
                  labelText: 'Driver Full Name',
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                key: const Key('admin_driver_login_id_field'),
                controller: _loginIdCtrl,
                decoration: const InputDecoration(
                  labelText: 'Driver Login ID (e.g. rashid.bus15)',
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                key: const Key('admin_driver_phone_field'),
                controller: _phoneCtrl,
                keyboardType: TextInputType.phone,
                decoration: const InputDecoration(
                  labelText: 'Driver Contact Phone (e.g. 0300 1234567)',
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _licenseCtrl,
                decoration: const InputDecoration(
                  labelText: 'HTV / LTV License No (optional)',
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _customPwdCtrl,
                decoration: const InputDecoration(
                  labelText: 'Custom Password (leave blank to auto-generate)',
                ),
              ),
              const SizedBox(height: 10),
              DropdownButtonFormField<String?>(
                initialValue: buses.any((b) => b.id == _assignBusId)
                    ? _assignBusId
                    : null,
                decoration: const InputDecoration(
                  labelText: 'Assign to Bus (optional)',
                ),
                items: <DropdownMenuItem<String?>>[
                  const DropdownMenuItem<String?>(
                    value: null,
                    child: Text('None'),
                  ),
                  ...buses.map(
                    (b) => DropdownMenuItem<String?>(
                      value: b.id,
                      child: Text('Bus ${b.busNumber} (${b.numberPlate})'),
                    ),
                  ),
                ],
                onChanged: (v) => setState(() => _assignBusId = v),
              ),
              if (_error != null) ...<Widget>[
                const SizedBox(height: 10),
                Text(
                  _error!,
                  style: const TextStyle(
                    color: CampusColors.error,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
              const SizedBox(height: 16),
              FilledButton(
                key: const Key('admin_submit_driver_btn'),
                onPressed: () async {
                  try {
                    final res = await unibus.adminCreateOrUpdateDriver(
                      existingProfileId: widget.existing?.profileId,
                      orgId: orgId,
                      fullName: _nameCtrl.text,
                      loginId: _loginIdCtrl.text,
                      contactPhone: _phoneCtrl.text,
                      licenseNo: _licenseCtrl.text,
                      customPassword: _customPwdCtrl.text,
                      assignToBusId: _assignBusId,
                    );
                    if (!context.mounted) return;
                    Navigator.of(context).pop();
                    AdminLiveFleetDashboardCard
                        .showOneTimeDriverCredentialsDialog(
                      context,
                      driver: res.driver,
                      password: res.assignedPassword,
                      universityName: auth.currentUniversity.name,
                    );
                  } catch (e) {
                    setState(
                      () => _error = e
                          .toString()
                          .replaceFirst('FormatException: ', '')
                          .replaceFirst('Bad state: ', ''),
                    );
                  }
                },
                child: Text(
                  isEdit
                      ? 'Save Driver & Update Credentials'
                      : 'Create Driver & Generate Credentials',
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AdminFleetBusesDriversAndStudentsSheet extends StatelessWidget {
  const _AdminFleetBusesDriversAndStudentsSheet({this.initialTab = 0});

  final int initialTab;

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthController>();
    final unibus = context.watch<UniBusController>();
    final orgId = auth.currentUniversityId;
    final buses = unibus.busesForOrg(orgId);
    final drivers = unibus.driversForOrg(orgId);
    final students = unibus.studentsForOrg(orgId);

    return DefaultTabController(
      length: 3,
      initialIndex: initialTab.clamp(0, 2),
      child: SafeArea(
        child: SizedBox(
          height: MediaQuery.sizeOf(context).height * 0.78,
          child: Column(
            children: <Widget>[
              const TabBar(
                tabs: <Widget>[
                  Tab(text: 'Buses'),
                  Tab(text: 'Drivers'),
                  Tab(text: 'Students'),
                ],
              ),
              Expanded(
                child: TabBarView(
                  children: <Widget>[
                    // Tab 0: Full Bus CRUD (Edit & Delete)
                    ListView.builder(
                      padding: const EdgeInsets.all(16),
                      itemCount: buses.length,
                      itemBuilder: (ctx, i) {
                        final bus = buses[i];
                        return Card(
                          margin: const EdgeInsets.only(bottom: 10),
                          child: ListTile(
                            leading: CircleAvatar(
                              backgroundColor: CampusColors.spaceIndigo,
                              child: Text(
                                bus.busNumber,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                            title: Text(
                              'Bus ${bus.busNumber} • ${bus.numberPlate}',
                              style: const TextStyle(
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            subtitle: Text(
                              'Capacity: ${bus.capacity} • Status: ${bus.status.toUpperCase()}\nDriver: ${bus.assignedDriverName ?? 'Unassigned'}',
                            ),
                            isThreeLine: true,
                            trailing: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: <Widget>[
                                IconButton(
                                  tooltip: 'Edit Bus',
                                  onPressed: () {
                                    Navigator.of(ctx).pop();
                                    AdminLiveFleetDashboardCard
                                        .showAddOrEditBusSheet(
                                      context,
                                      existing: bus,
                                    );
                                  },
                                  icon: const Icon(Icons.edit_rounded),
                                ),
                                IconButton(
                                  tooltip: 'Remove Bus',
                                  onPressed: () => unibus.deleteBus(bus.id),
                                  icon: const Icon(
                                    Icons.delete_outline_rounded,
                                    color: CampusColors.error,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),

                    // Tab 1: Full Driver CRUD (Edit, Reset Password, Delete)
                    ListView.builder(
                      padding: const EdgeInsets.all(16),
                      itemCount: drivers.length,
                      itemBuilder: (ctx, i) {
                        final drv = drivers[i];
                        return Card(
                          margin: const EdgeInsets.only(bottom: 10),
                          child: ListTile(
                            title: Text(
                              '${drv.fullName} (${drv.loginId})',
                              style: const TextStyle(
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            subtitle: Text(
                              'Phone: ${drv.contactPhone} • Bus: ${drv.assignedBusNumber ?? 'Unassigned'}'
                              '${drv.credentialsLocked ? '\nLOCKED: credentials changed outside admin' : ''}',
                            ),
                            trailing: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: <Widget>[
                                IconButton(
                                  tooltip: 'Edit Driver',
                                  onPressed: () {
                                    Navigator.of(ctx).pop();
                                    AdminLiveFleetDashboardCard
                                        .showCreateOrEditDriverSheet(
                                      context,
                                      existing: drv,
                                    );
                                  },
                                  icon: const Icon(Icons.edit_rounded, size: 20),
                                ),
                                TextButton(
                                  key: Key('reset_driver_pwd_${drv.loginId}'),
                                  onPressed: () async {
                                    final newPwd =
                                        await unibus.adminResetDriverPassword(
                                      driverProfileId: drv.profileId,
                                    );
                                    if (!context.mounted) return;
                                    AdminLiveFleetDashboardCard
                                        .showOneTimeDriverCredentialsDialog(
                                      context,
                                      driver: drv,
                                      password: newPwd,
                                      universityName:
                                          auth.currentUniversity.name,
                                    );
                                  },
                                  child: const Text('Reset Pwd'),
                                ),
                                IconButton(
                                  tooltip: 'Remove Driver',
                                  onPressed: () =>
                                      unibus.deleteDriver(drv.profileId),
                                  icon: const Icon(
                                    Icons.delete_outline_rounded,
                                    color: CampusColors.error,
                                    size: 20,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),

                    // Tab 2: Student Roster
                    ListView.builder(
                      padding: const EdgeInsets.all(16),
                      itemCount: students.length,
                      itemBuilder: (ctx, i) {
                        final stu = students[i];
                        return Card(
                          margin: const EdgeInsets.only(bottom: 10),
                          child: ListTile(
                            title: Text(
                              stu.fullName,
                              style: const TextStyle(
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            subtitle: Text(
                              '${stu.phone} • Bus ${stu.busNumber ?? '-'} • ${stu.boardingStopName ?? '-'}',
                            ),
                            trailing: DropdownButton<String>(
                              value: buses.any((b) => b.id == stu.busId)
                                  ? stu.busId
                                  : (buses.isNotEmpty ? buses.first.id : null),
                              underline: const SizedBox.shrink(),
                              items: buses
                                  .map(
                                    (b) => DropdownMenuItem<String>(
                                      value: b.id,
                                      child: Text('Bus ${b.busNumber}'),
                                    ),
                                  )
                                  .toList(),
                              onChanged: (newBusId) {
                                if (newBusId != null) {
                                  unibus.adminUpdateStudentAssignment(
                                    studentProfileId: stu.profileId,
                                    newBusId: newBusId,
                                  );
                                }
                              },
                            ),
                          ),
                        );
                      },
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
