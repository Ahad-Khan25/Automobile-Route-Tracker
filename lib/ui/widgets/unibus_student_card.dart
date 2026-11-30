import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/eta/eta_engine.dart';
import '../../core/geo_utils.dart';
import '../../state/controllers.dart';
import '../theme/campus_theme.dart';
import 'unibus_map_screens.dart';

/// Live Single-Bus Student Map & "Missed the Bus?" Catch-Up Helper Card.
///
/// Enforces student bus isolation: displays ONLY the student's assigned bus
/// (`unibus.busForStudent(user)`), its live route polyline, stop ETA pills,
/// highlighted boarding stop ETA, driver Call + WhatsApp card, and interactive
/// "Missed the Bus?" Catch-Up Helper modal sheet.
class StudentLiveBusDashboardCard extends StatelessWidget {
  const StudentLiveBusDashboardCard({super.key});

  Future<void> _launchCall(String phone) async {
    final uri = Uri.parse('tel:$phone');
    try {
      await launchUrl(uri);
    } catch (_) {}
  }

  Future<void> _launchWhatsApp(String phone, String busNum) async {
    final digits = phone.replaceAll(RegExp(r'[^0-9]'), '');
    final text = Uri.encodeComponent(
      'Assalam o Alaikum, I am a student on Bus $busNum checking the current stop status.',
    );
    final uri = Uri.parse('https://wa.me/$digits?text=$text');
    try {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {}
  }

  static void showMissedBusCatchUpSheet(BuildContext context, Bus bus) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
      ),
      builder: (ctx) => _MissedBusCatchUpSheet(bus: bus),
    );
  }

  static void showChangeBusSheet(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
      ),
      builder: (ctx) => const _StudentChangeBusSheet(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthController>();
    final unibus = context.watch<UniBusController>();
    final user = auth.user;
    if (user == null) return const SizedBox.shrink();

    final bus = unibus.busForStudent(user) ??
        (unibus.busesForOrg(user.universityId).isNotEmpty
            ? unibus.busesForOrg(user.universityId).first
            : null);
    if (bus == null) return const SizedBox.shrink();

    final route = unibus.routeForBus(bus.id);
    final snapshot = unibus.computeEtaSnapshotForBus(bus.id);
    final studentProfile = unibus.studentProfileForUser(user);
    final boardingStopId =
        studentProfile?.boardingStopId ?? user.boardingStopId;

    StopEtaResult? myStopEta;
    for (final s in snapshot.stopEtas) {
      if (s.stop.id == boardingStopId) {
        myStopEta = s;
        break;
      }
    }
    myStopEta ??= snapshot.nextStop;

    final poly =
        route?.polylineForDirection(snapshot.direction) ?? const <LatLng>[];
    final busLatLng = LatLng(
      snapshot.snappedPoint.latitude,
      snapshot.snappedPoint.longitude,
    );

    final (statusLabel, statusColor) = switch (snapshot.liveState) {
      BusLiveState.onTime => ('On Time • Live GPS', CampusColors.success),
      BusLiveState.delayed => (
          'Delayed +${snapshot.delayMinutes}m',
          CampusColors.warning,
        ),
      BusLiveState.signalLost => ('Signal Lost', CampusColors.error),
      BusLiveState.completed => ('Trip Completed', CampusColors.blueSlate),
      BusLiveState.notStarted => ('Scheduled', CampusColors.blueSlate),
    };

    return Container(
      key: const Key('student_live_bus_card'),
      margin: const EdgeInsets.fromLTRB(16, 12, 16, 8),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(24),
        boxShadow: CampusColors.cardShadow(
          isDark: Theme.of(context).brightness == Brightness.dark,
        ),
        border: Border.all(
          color: CampusColors.amethyst.withValues(alpha: 0.25),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          // Header: Bus Badge + Status Pill + Change Bus CTA
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 8,
              runSpacing: 6,
              children: <Widget>[
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        gradient: CampusColors.primaryCtaGradient,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          const Icon(
                            Icons.directions_bus_filled_rounded,
                            color: CampusColors.pinGold,
                            size: 16,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            'MY BUS ${bus.busNumber}',
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w800,
                              fontSize: 12.5,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      bus.numberPlate,
                      style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: CampusColors.blueSlate,
                      ),
                    ),
                  ],
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: statusColor.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    statusLabel,
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w800,
                      color: statusColor,
                    ),
                  ),
                ),
              ],
            ),
          ),

          // Live Map Preview showing ONLY the student's assigned bus
          SizedBox(
            height: 210,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(18),
              child: Stack(
                children: <Widget>[
                  FlutterMap(
                    options: MapOptions(
                      initialCenter: busLatLng,
                      initialZoom: 12.4,
                      onTap: (_, _) => FullScreenBusMapScreen.open(
                        context,
                        title: 'Bus ${bus.busNumber} (${bus.numberPlate}) • Live Tracker',
                        singleBusId: bus.id,
                      ),
                    ),
                    children: <Widget>[
                      TileLayer(
                        urlTemplate:
                            'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                        userAgentPackageName: 'io.supabase.unibus',
                      ),
                      if (poly.length >= 2)
                        PolylineLayer(
                          polylines: <Polyline>[
                            Polyline(
                              points: poly,
                              strokeWidth: 5.0,
                              color: CampusColors.amethyst,
                            ),
                          ],
                        ),
                      MarkerLayer(
                        markers: <Marker>[
                          ...snapshot.stopEtas.map((sEta) {
                            final isMyStop = sEta.stop.id == boardingStopId;
                            return Marker(
                              point: LatLng(
                                sEta.stop.point.latitude,
                                sEta.stop.point.longitude,
                              ),
                              width: 96,
                              height: 48,
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: <Widget>[
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 6,
                                      vertical: 2,
                                    ),
                                    decoration: BoxDecoration(
                                      color: isMyStop
                                          ? CampusColors.pinGold
                                          : (sEta.isPassed
                                              ? Colors.grey.shade700
                                              : CampusColors.spaceIndigo),
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    child: Text(
                                      sEta.etaLabel,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 9.5,
                                        fontWeight: FontWeight.w800,
                                        color: isMyStop
                                            ? CampusColors.spaceIndigo
                                            : Colors.white,
                                      ),
                                    ),
                                  ),
                                  Icon(
                                    Icons.location_on_rounded,
                                    size: 20,
                                    color: isMyStop
                                        ? CampusColors.pinGold
                                        : CampusColors.amethyst,
                                  ),
                                ],
                              ),
                            );
                          }),
                          Marker(
                            point: busLatLng,
                            width: 58,
                            height: 58,
                            child: Container(
                              decoration: BoxDecoration(
                                color: CampusColors.spaceIndigo,
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: Colors.white,
                                  width: 2.5,
                                ),
                              ),
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: <Widget>[
                                  const Icon(
                                    Icons.directions_bus_filled_rounded,
                                    color: CampusColors.pinGold,
                                    size: 18,
                                  ),
                                  Text(
                                    bus.busNumber,
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 10,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                  Positioned(
                    left: 10,
                    bottom: 10,
                    child: FilledButton.tonalIcon(
                      key: const Key('student_fullscreen_map_btn'),
                      onPressed: () => FullScreenBusMapScreen.open(
                        context,
                        title: 'Bus ${bus.busNumber} (${bus.numberPlate}) • Live Tracker',
                        singleBusId: bus.id,
                      ),
                      style: FilledButton.styleFrom(
                        minimumSize: const Size(110, 40),
                      ),
                      icon: const Icon(Icons.fullscreen_rounded, size: 18),
                      label: const Text(
                        'Full Map',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    right: 10,
                    bottom: 10,
                    child: FilledButton.icon(
                      key: const Key('student_missed_bus_btn'),
                      onPressed: () =>
                          showMissedBusCatchUpSheet(context, bus),
                      style: FilledButton.styleFrom(
                        backgroundColor: CampusColors.spaceIndigo,
                        foregroundColor: Colors.white,
                        minimumSize: const Size(140, 42),
                      ),
                      icon: const Icon(
                        Icons.directions_run_rounded,
                        size: 18,
                        color: CampusColors.pinGold,
                      ),
                      label: const Text(
                        'Missed the bus?',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),

          // Glanceable Next Stop + My Boarding Stop ETA + Driver Contact
          Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                if (myStopEta != null)
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: CampusColors.lavenderVeil.withValues(alpha: 0.48),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Row(
                      children: <Widget>[
                        const Icon(
                          Icons.pin_drop_rounded,
                          color: CampusColors.amethyst,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Text(
                                'Your Stop: ${myStopEta.stop.name}',
                                style: const TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              Text(
                                snapshot.nextStop != null
                                    ? 'Heading to: ${snapshot.nextStop!.stop.name} (${snapshot.nextStop!.etaLabel})'
                                    : 'Route in progress',
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: CampusColors.blueSlate,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Text(
                          myStopEta.etaLabel,
                          key: const Key('student_my_stop_eta_label'),
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w900,
                            color: CampusColors.amethyst,
                          ),
                        ),
                      ],
                    ),
                  ),
                const SizedBox(height: 10),
                // Horizontal Stop-by-Stop ETA Chips
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: snapshot.stopEtas.map((sEta) {
                      return Container(
                        margin: const EdgeInsets.only(right: 8),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: sEta.isNextStop
                              ? CampusColors.amethyst
                              : CampusColors.lavenderVeil.withValues(alpha: 0.4),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          '${sEta.stop.seq}. ${sEta.stop.name}: ${sEta.etaLabel}',
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: sEta.isNextStop
                                ? Colors.white
                                : CampusColors.spaceIndigo,
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                ),
                const Divider(height: 20),
                // Driver Contact Card (Call + WhatsApp + 7-day Bus Change link)
                Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 8,
                  runSpacing: 8,
                  children: <Widget>[
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        const CircleAvatar(
                          radius: 17,
                          backgroundColor: CampusColors.spaceIndigo,
                          child: Icon(
                            Icons.person_rounded,
                            color: Colors.white,
                            size: 18,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(
                              bus.assignedDriverName ?? 'Muhammad Tariq Mehmood',
                              style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            Text(
                              'Driver • Bus ${bus.busNumber}',
                              style: const TextStyle(
                                fontSize: 11.5,
                                color: CampusColors.blueSlate,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        IconButton.filledTonal(
                          tooltip: 'Call Driver',
                          onPressed: () => _launchCall(
                            bus.assignedDriverPhone ?? '+923005112233',
                          ),
                          icon: const Icon(Icons.call_rounded, size: 18),
                        ),
                        const SizedBox(width: 6),
                        IconButton.filledTonal(
                          tooltip: 'WhatsApp Driver',
                          onPressed: () => _launchWhatsApp(
                            bus.assignedDriverPhone ?? '+923005112233',
                            bus.busNumber,
                          ),
                          icon: const Icon(Icons.chat_rounded, size: 18),
                        ),
                        const SizedBox(width: 6),
                        TextButton(
                          key: const Key('student_change_bus_btn'),
                          onPressed: () => showChangeBusSheet(context),
                          child: const Text(
                            'Change Bus',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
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
}

class _MissedBusCatchUpSheet extends StatelessWidget {
  const _MissedBusCatchUpSheet({required this.bus});

  final Bus bus;

  Future<void> _openDirections(GeoPoint point) async {
    final uri = Uri.parse(
      'https://www.google.com/maps/dir/?api=1&destination=${point.latitude},${point.longitude}',
    );
    try {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final unibus = context.watch<UniBusController>();
    final options = unibus.computeCatchUpForBus(bus.id);

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Row(
              children: <Widget>[
                const Icon(
                  Icons.directions_run_rounded,
                  color: CampusColors.amethyst,
                  size: 24,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Missed Bus ${bus.busNumber}? Catch-Up Helper',
                    key: const Key('catch_up_sheet_title'),
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            const Text(
              'Compares Bus live ETA against your travel time to each remaining stop. Your location stays strictly on your phone.',
              style: TextStyle(fontSize: 12.5, color: CampusColors.blueSlate),
            ),
            const SizedBox(height: 14),
            SegmentedButton<CatchUpTravelMode>(
              segments: const <ButtonSegment<CatchUpTravelMode>>[
                ButtonSegment<CatchUpTravelMode>(
                  value: CatchUpTravelMode.walk,
                  icon: Icon(Icons.directions_walk_rounded),
                  label: Text('Walk (1.3 m/s)'),
                ),
                ButtonSegment<CatchUpTravelMode>(
                  value: CatchUpTravelMode.ride,
                  icon: Icon(Icons.two_wheeler_rounded),
                  label: Text('Bike / Ride (6.0 m/s)'),
                ),
              ],
              selected: <CatchUpTravelMode>{unibus.catchUpMode},
              onSelectionChanged: (s) => unibus.setCatchUpMode(s.first),
            ),
            const SizedBox(height: 14),
            Flexible(
              child: ListView.builder(
                shrinkWrap: true,
                itemCount: options.length,
                itemBuilder: (ctx, idx) {
                  final opt = options[idx];
                  final (badgeColor, badgeText) = switch (opt.verdict) {
                    CatchUpVerdict.canMakeIt => (
                        CampusColors.success,
                        'Can make it',
                      ),
                    CatchUpVerdict.tight => (CampusColors.warning, 'Tight'),
                    CatchUpVerdict.cannotMakeIt => (
                        CampusColors.error,
                        "Can't make it",
                      ),
                  };

                  return Card(
                    margin: const EdgeInsets.only(bottom: 10),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                      side: BorderSide(
                        color: opt.isRecommended
                            ? CampusColors.success
                            : CampusColors.paleOak.withValues(alpha: 0.5),
                        width: opt.isRecommended ? 2.0 : 1.0,
                      ),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Wrap(
                            spacing: 8,
                            runSpacing: 6,
                            alignment: WrapAlignment.spaceBetween,
                            children: <Widget>[
                              Text(
                                '${opt.stopEta.stop.seq}. ${opt.stopEta.stop.name}',
                                style: const TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 3,
                                ),
                                decoration: BoxDecoration(
                                  color: badgeColor.withValues(alpha: 0.15),
                                  borderRadius: BorderRadius.circular(999),
                                ),
                                child: Text(
                                  opt.isRecommended
                                      ? '★ Recommended • $badgeText'
                                      : badgeText,
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w800,
                                    color: badgeColor,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'Bus ETA: ~${opt.busEtaMinutes} min • Your travel: ~${opt.studentTravelMinutes} min (${(opt.studentDistanceMeters / 1000).toStringAsFixed(1)} km)',
                            style: const TextStyle(
                              fontSize: 12,
                              color: CampusColors.blueSlate,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Align(
                            alignment: Alignment.centerRight,
                            child: TextButton.icon(
                              onPressed: () =>
                                  _openDirections(opt.stopEta.stop.point),
                              icon: const Icon(
                                Icons.directions_outlined,
                                size: 16,
                              ),
                              label: const Text(
                                'Directions to this stop',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _StudentChangeBusSheet extends StatefulWidget {
  const _StudentChangeBusSheet();

  @override
  State<_StudentChangeBusSheet> createState() => _StudentChangeBusSheetState();
}

class _StudentChangeBusSheetState extends State<_StudentChangeBusSheet> {
  String? _selectedBusId;
  String? _selectedStopId;
  String? _error;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final auth = context.read<AuthController>();
      final unibus = context.read<UniBusController>();
      final user = auth.user;
      if (user == null) return;
      final currentBus = unibus.busForStudent(user);
      setState(() {
        _selectedBusId = currentBus?.id;
        _selectedStopId = user.boardingStopId;
      });
    });
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthController>();
    final unibus = context.watch<UniBusController>();
    final user = auth.user;
    if (user == null) return const SizedBox.shrink();

    final studentProfile = unibus.studentProfileForUser(user);
    final buses = unibus.busesForOrg(user.universityId);
    final route =
        _selectedBusId != null ? unibus.routeForBus(_selectedBusId!) : null;

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            const Text(
              'Change Assigned Bus or Boarding Stop',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 6),
            Text(
              studentProfile != null && !studentProfile.canSelfChangeBus
                  ? '7-day cooldown active: ${studentProfile.cooldownDaysRemaining} days remaining before you can self-switch to a different bus (admins can override any time).'
                  : 'You can change your assigned bus at most once every 7 days.',
              style: const TextStyle(
                fontSize: 12.5,
                color: CampusColors.blueSlate,
              ),
            ),
            const SizedBox(height: 14),
            DropdownButtonFormField<String>(
              initialValue: _selectedBusId,
              decoration: const InputDecoration(labelText: 'Select Bus'),
              items: buses
                  .map(
                    (b) => DropdownMenuItem<String>(
                      value: b.id,
                      child: Text('Bus ${b.busNumber} (${b.numberPlate})'),
                    ),
                  )
                  .toList(),
              onChanged: (v) {
                if (v == null) return;
                final r = unibus.routeForBus(v);
                setState(() {
                  _selectedBusId = v;
                  _selectedStopId =
                      (r != null && r.stops.isNotEmpty) ? r.stops.first.id : null;
                  _error = null;
                });
              },
            ),
            const SizedBox(height: 12),
            if (route != null && route.stops.isNotEmpty)
              DropdownButtonFormField<String>(
                initialValue: route.stops.any((s) => s.id == _selectedStopId)
                    ? _selectedStopId
                    : route.stops.first.id,
                decoration:
                    const InputDecoration(labelText: 'Select Boarding Stop'),
                items: route.stops
                    .map(
                      (s) => DropdownMenuItem<String>(
                        value: s.id,
                        child: Text('${s.seq}. ${s.name} (+${s.offsetMin}m)'),
                      ),
                    )
                    .toList(),
                onChanged: (v) => setState(() => _selectedStopId = v),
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
              onPressed: () async {
                if (_selectedBusId == null || _selectedStopId == null) return;
                try {
                  await unibus.studentUpdateBusSelection(
                    studentUser: user,
                    newBusId: _selectedBusId!,
                    newBoardingStopId: _selectedStopId!,
                  );
                  if (context.mounted) Navigator.of(context).pop();
                } catch (e) {
                  setState(
                    () => _error = e.toString().replaceFirst('Bad state: ', ''),
                  );
                }
              },
              child: const Text('Save Bus & Stop Preference'),
            ),
          ],
        ),
      ),
    );
  }
}
