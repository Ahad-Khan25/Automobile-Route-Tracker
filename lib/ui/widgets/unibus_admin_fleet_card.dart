import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/eta/eta_engine.dart';
import '../../state/controllers.dart';
import '../theme/campus_theme.dart';

/// Admin Live Fleet Map + Buses, Drivers, Routes/Stops, Schedules & Students
/// Management Card embedded at the top of the Admin Dashboard.
///
/// Features:
/// - Live Fleet Map showing ALL active buses of the admin's university, labeled
///   with bus number (`12`, `7B`, `3A`), status color, and heading.
/// - Filter chips (`All`, `On trip`, `Delayed`, `Not started`, `Signal lost`) +
///   searchable bus picker + single-bus focus sheet.
/// - Quick management actions:
///   - `+ Add Bus` (alphanumeric `1..10` uppercase, number plate, capacity, assign driver)
///   - `+ Create Driver Login` (shows one-time CSPRNG password dialog with Copy + WhatsApp share,
///     reset password, disable/enable, and "Locked: credentials changed outside admin" badge)
///   - `Manage Route Stops` (add stop with scheduled offset & dwell, reorder, terminal flag)
///   - `Students & Join Code` (rotate university join code, override 7-day student bus cooldown)
class AdminLiveFleetDashboardCard extends StatelessWidget {
  const AdminLiveFleetDashboardCard({super.key});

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

  static void showCreateDriverSheet(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
      ),
      builder: (ctx) => const _AdminCreateDriverSheet(),
    );
  }

  static void showManageDriversAndRosterSheet(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
      ),
      builder: (ctx) => const _AdminDriversAndStudentsSheet(),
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
                  'Driver Credentials (Shown Once)',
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
                'Save or share these credentials now. The password hash is snapshotted in the database so the driver cannot alter it outside admin control.',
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

    final focusedBus = unibus.focusedBusId != null
        ? unibus.busById(unibus.focusedBusId)
        : (filteredBuses.isNotEmpty ? filteredBuses.first : null);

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
                // Fleet Status Filter Chips (All, On trip, Delayed, Not started, Signal lost)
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

          // Live Fleet Map with all buses labeled by busNumber
          SizedBox(
            height: 220,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(18),
              child: FlutterMap(
                options: MapOptions(
                  initialCenter: centerLatLng,
                  initialZoom: 11.4,
                ),
                children: <Widget>[
                  TileLayer(
                    urlTemplate:
                        'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                    userAgentPackageName: 'io.supabase.unibus',
                  ),
                  if (focusedBus != null)
                    Builder(
                      builder: (_) {
                        final r = unibus.routeForBus(focusedBus.id);
                        final snap =
                            unibus.computeEtaSnapshotForBus(focusedBus.id);
                        final poly =
                            r?.polylineForDirection(snap.direction) ??
                                const <LatLng>[];
                        if (poly.length < 2) return const SizedBox.shrink();
                        return PolylineLayer(
                          polylines: <Polyline>[
                            Polyline(
                              points: poly,
                              strokeWidth: 4.5,
                              color: CampusColors.amethyst,
                            ),
                          ],
                        );
                      },
                    ),
                  MarkerLayer(
                    markers: filteredBuses.map((bus) {
                      final snap = unibus.computeEtaSnapshotForBus(bus.id);
                      final isFocused = focusedBus?.id == bus.id;
                      final pt = LatLng(
                        snap.snappedPoint.latitude,
                        snap.snappedPoint.longitude,
                      );
                      final badgeBg = switch (snap.liveState) {
                        BusLiveState.onTime => CampusColors.success,
                        BusLiveState.delayed => CampusColors.warning,
                        BusLiveState.signalLost => CampusColors.error,
                        _ => CampusColors.spaceIndigo,
                      };

                      return Marker(
                        point: pt,
                        width: 78,
                        height: 62,
                        child: GestureDetector(
                          onTap: () => unibus.setFocusedBusId(bus.id),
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
                                    width: isFocused ? 2.2 : 1.2,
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
                    }).toList(),
                  ),
                ],
              ),
            ),
          ),

          // Focused Bus Quick Status Bar + Bus Selector Pills
          Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: filteredBuses.map((b) {
                      final selected = focusedBus?.id == b.id;
                      final snap = unibus.computeEtaSnapshotForBus(b.id);
                      return Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: ChoiceChip(
                          key: Key('fleet_focus_bus_${b.busNumber}'),
                          selected: selected,
                          onSelected: (_) => unibus.setFocusedBusId(b.id),
                          label: Text(
                            'Bus ${b.busNumber} • ${snap.nextStop != null ? '${snap.nextStop!.stop.name} (${snap.nextStop!.etaLabel})' : 'Idle'}',
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                ),
                const SizedBox(height: 10),
                // Admin Fleet Quick Actions Row (+ Add Bus, + Create Driver Login, Roster & Credentials)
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
                      onPressed: () => showCreateDriverSheet(context),
                      icon: const Icon(Icons.badge_rounded, size: 17),
                      label: const Text('+ Driver Login'),
                    ),
                    OutlinedButton.icon(
                      key: const Key('admin_drivers_roster_btn'),
                      onPressed: () =>
                          showManageDriversAndRosterSheet(context),
                      icon: const Icon(Icons.people_alt_outlined, size: 17),
                      label: Text(
                        'Drivers (${drivers.length}) & Students (${students.length})',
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
              Text(
                widget.existing == null ? 'Add University Bus' : 'Edit Bus',
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                ),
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
              TextField(
                controller: _capCtrl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Seating Capacity',
                ),
              ),
              const SizedBox(height: 10),
              DropdownButtonFormField<String?>(
                initialValue: _driverId,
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
                child: const Text('Save Bus'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AdminCreateDriverSheet extends StatefulWidget {
  const _AdminCreateDriverSheet();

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
              const Text(
                'Create Driver Login (Admin-Controlled)',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 6),
              const Text(
                'Creates a synthetic driver auth identity (<login_id>@drivers.unibus.invalid) and snapshots the password hash in the database.',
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
                controller: _customPwdCtrl,
                decoration: const InputDecoration(
                  labelText: 'Custom Password (leave blank to auto-generate)',
                ),
              ),
              const SizedBox(height: 10),
              DropdownButtonFormField<String?>(
                initialValue: _assignBusId,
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
                child: const Text('Create Driver & Generate Credentials'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AdminDriversAndStudentsSheet extends StatelessWidget {
  const _AdminDriversAndStudentsSheet();

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthController>();
    final unibus = context.watch<UniBusController>();
    final orgId = auth.currentUniversityId;
    final drivers = unibus.driversForOrg(orgId);
    final students = unibus.studentsForOrg(orgId);
    final buses = unibus.busesForOrg(orgId);

    return DefaultTabController(
      length: 2,
      child: SafeArea(
        child: SizedBox(
          height: MediaQuery.sizeOf(context).height * 0.72,
          child: Column(
            children: <Widget>[
              const TabBar(
                tabs: <Widget>[
                  Tab(text: 'Drivers & Credentials'),
                  Tab(text: 'Student Roster'),
                ],
              ),
              Expanded(
                child: TabBarView(
                  children: <Widget>[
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
                            trailing: TextButton(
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
                                  universityName: auth.currentUniversity.name,
                                );
                              },
                              child: const Text('Reset Pwd'),
                            ),
                          ),
                        );
                      },
                    ),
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
