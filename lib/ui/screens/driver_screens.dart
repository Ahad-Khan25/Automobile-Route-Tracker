import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/constants.dart';
import '../../core/eta/eta_engine.dart';
import '../../state/controllers.dart';
import '../theme/campus_theme.dart';
import '../widgets/unibus_map_screens.dart';

/// Driver App Shell (`lib/ui/screens/driver_screens.dart`)
///
/// Features:
/// - Assigned Bus & Route card (Bus Number, Plate, University, Route summary, Schedule)
/// - Prominent `"Call Transport Admin"` button
/// - `"Start Trip"` button with `Outbound (Morning Pick-up)` / `Inbound (Afternoon Drop)` selector
/// - Active Trip Map Console:
///   - Live route polyline, ordered stop pins with live ETA pills, animated bus marker
///   - Top HUD banner: Next Stop, distance, ETA, speed (km/h), GPS health chip
///   - Built-in **Demo Route Replay / Simulation** switch (for indoor evaluation)
///   - Large thumb-friendly action buttons:
///     - `"Arrived at <stop>"` / `"Departed"`
///     - `"Report Delay"` (`Traffic`, `Breakdown`, `Weather`, `Other`)
///     - `"End Trip"`
/// - Profile sheet with NO change-password UI (enforcing admin-only driver credential control).
class DriverShellScreen extends StatefulWidget {
  const DriverShellScreen({super.key});

  @override
  State<DriverShellScreen> createState() => _DriverShellScreenState();
}

class _DriverShellScreenState extends State<DriverShellScreen> {
  final MapController _mapController = MapController();
  String _selectedDirection = 'outbound';
  int _selectedNavIndex = 0; // 0 = Console / Map, 1 = Schedule & Stops, 2 = Profile

  Future<void> _callAdmin() async {
    final uri = Uri.parse('tel:$kSupportPhoneDisplay');
    try {
      await launchUrl(uri);
    } catch (_) {}
  }

  Future<void> _showReportDelaySheet(BuildContext context, Bus bus) async {
    final unibus = context.read<UniBusController>();
    int selectedMinutes = 10;
    String selectedReason = 'Traffic';
    const reasons = <String>['Traffic', 'Breakdown', 'Weather', 'Other'];
    const minuteChoices = <int>[5, 10, 15, 25];

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setSheetState) {
            return SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 18, 20, 24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    Text(
                      'Report Trip Delay • Bus ${bus.busNumber}',
                      style: Theme.of(ctx).textTheme.titleLarge?.copyWith(
                            fontWeight: FontWeight.w800,
                          ),
                    ),
                    const SizedBox(height: 6),
                    const Text(
                      'Notifies the university transport admin and updates live student stop ETAs immediately.',
                      style: TextStyle(
                        fontSize: 12.5,
                        color: CampusColors.blueSlate,
                      ),
                    ),
                    const SizedBox(height: 16),
                    const Text(
                      'Delay Reason',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: reasons.map((r) {
                        final active = selectedReason == r;
                        return ChoiceChip(
                          label: Text(r),
                          selected: active,
                          onSelected: (_) =>
                              setSheetState(() => selectedReason = r),
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 14),
                    const Text(
                      'Estimated Delay (minutes)',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: minuteChoices.map((m) {
                        final active = selectedMinutes == m;
                        return ChoiceChip(
                          label: Text('+$m min'),
                          selected: active,
                          onSelected: (_) =>
                              setSheetState(() => selectedMinutes = m),
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 20),
                    FilledButton.icon(
                      key: const Key('driver_confirm_delay_btn'),
                      onPressed: () async {
                        await unibus.driverReportDelay(
                          busId: bus.id,
                          delayMinutes: selectedMinutes,
                          reason: selectedReason,
                        );
                        if (ctx.mounted) Navigator.of(ctx).pop();
                      },
                      style: FilledButton.styleFrom(
                        minimumSize: const Size(double.infinity, 52),
                        backgroundColor: CampusColors.warning,
                        foregroundColor: Colors.black87,
                      ),
                      icon: const Icon(Icons.warning_amber_rounded),
                      label: Text(
                        'Broadcast +$selectedMinutes min Delay ($selectedReason)',
                        style: const TextStyle(fontWeight: FontWeight.w800),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthController>();
    final unibus = context.watch<UniBusController>();
    final user = auth.user;
    if (user == null) {
      return const SizedBox.shrink();
    }

    final bus = unibus.busForDriver(user);
    final driverProfile = unibus.driverProfileForUser(user);
    final activeTrip = bus != null ? unibus.activeTripForBus(bus.id) : null;
    final route = bus != null ? unibus.routeForBus(bus.id) : null;
    final etaSnapshot = bus != null
        ? unibus.computeEtaSnapshotForBus(
            bus.id,
            fallbackDirection: _selectedDirection,
          )
        : null;

    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: <Widget>[
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: CampusColors.amethyst,
                borderRadius: BorderRadius.circular(999),
              ),
              child: Text(
                bus != null ? 'BUS ${bus.busNumber}' : 'DRIVER',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                user.fullName,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 15.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
        actions: <Widget>[
          IconButton(
            tooltip: 'Full Screen Map',
            onPressed: bus == null
                ? null
                : () => FullScreenBusMapScreen.open(
                      context,
                      title: 'Driver Console • Bus ${bus.busNumber}',
                      singleBusId: bus.id,
                    ),
            icon: const Icon(Icons.fullscreen_rounded),
          ),
          IconButton(
            tooltip: 'Call Transport Admin',
            onPressed: _callAdmin,
            icon: const Icon(Icons.support_agent_rounded),
          ),
          IconButton(
            tooltip: 'WhatsApp Transport Admin',
            onPressed: () async {
              final uri = Uri.parse(
                'https://wa.me/$kSupportWhatsApp?text=${Uri.encodeComponent('Assalam o Alaikum Admin, Driver ${user.fullName} (Bus ${bus?.busNumber ?? '-'}) here.')}',
              );
              try {
                await launchUrl(uri, mode: LaunchMode.externalApplication);
              } catch (_) {}
            },
            icon: const Icon(Icons.chat_rounded),
          ),
          IconButton(
            key: const Key('driver_signout_btn'),
            tooltip: 'Sign out',
            onPressed: activeTrip != null
                ? () {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text(
                          'Please end your active trip before signing out.',
                        ),
                      ),
                    );
                  }
                : auth.signOut,
            icon: const Icon(Icons.logout_rounded),
          ),
        ],
      ),
      body: Column(
        children: <Widget>[
          if (driverProfile != null && driverProfile.credentialsLocked)
            Container(
              width: double.infinity,
              color: CampusColors.error,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              child: const Row(
                children: <Widget>[
                  Icon(Icons.lock_rounded, color: Colors.white, size: 18),
                  SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Locked: credentials changed outside admin. All trip actions are disabled until your transport admin resets your password.',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          Expanded(
            child: switch (_selectedNavIndex) {
              0 => _buildTripConsoleTab(
                  context,
                  unibus,
                  user,
                  bus,
                  route,
                  activeTrip,
                  etaSnapshot,
                ),
              1 => _buildScheduleAndStopsTab(
                  context,
                  unibus,
                  bus,
                  route,
                  etaSnapshot,
                ),
              _ => _buildDriverProfileTab(context, auth, user, driverProfile, bus),
            },
          ),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _selectedNavIndex,
        onDestinationSelected: (idx) =>
            setState(() => _selectedNavIndex = idx),
        destinations: const <NavigationDestination>[
          NavigationDestination(
            icon: Icon(Icons.navigation_outlined),
            selectedIcon: Icon(Icons.navigation_rounded),
            label: 'Trip Console',
          ),
          NavigationDestination(
            icon: Icon(Icons.timeline_outlined),
            selectedIcon: Icon(Icons.timeline_rounded),
            label: 'Stops & ETAs',
          ),
          NavigationDestination(
            icon: Icon(Icons.badge_outlined),
            selectedIcon: Icon(Icons.badge_rounded),
            label: 'Driver Info',
          ),
        ],
      ),
    );
  }

  Widget _buildTripConsoleTab(
    BuildContext context,
    UniBusController unibus,
    AppUser user,
    Bus? bus,
    BusRoute? route,
    BusTrip? activeTrip,
    TripEtaSnapshot? etaSnapshot,
  ) {
    if (bus == null || route == null || etaSnapshot == null) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Text(
            'No bus is currently assigned to your driver account. Please contact your University Transport Admin.',
            textAlign: TextAlign.center,
          ),
        ),
      );
    }

    final poly = route.polylineForDirection(etaSnapshot.direction);
    final busLatLng = LatLng(
      etaSnapshot.snappedPoint.latitude,
      etaSnapshot.snappedPoint.longitude,
    );
    final nextStop = etaSnapshot.nextStop;
    final speedKmh = (etaSnapshot.smoothedSpeedMps * 3.6).round();

    return Stack(
      children: <Widget>[
        // Live FlutterMap (tapping opens Full Screen Bus Map)
        FlutterMap(
          mapController: _mapController,
          options: MapOptions(
            initialCenter: busLatLng,
            initialZoom: 12.6,
            onTap: (_, _) => FullScreenBusMapScreen.open(
              context,
              title: 'Driver Console • Bus ${bus.busNumber} (${bus.numberPlate})',
              singleBusId: bus.id,
            ),
          ),
          children: <Widget>[
            TileLayer(
              urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
              userAgentPackageName: 'io.supabase.unibus',
            ),
            if (poly.length >= 2)
              PolylineLayer(
                polylines: <Polyline>[
                  Polyline(
                    points: poly,
                    strokeWidth: 5.5,
                    color: CampusColors.amethyst,
                  ),
                ],
              ),
            MarkerLayer(
              markers: <Marker>[
                ...etaSnapshot.stopEtas.map((sEta) {
                  return Marker(
                    point: LatLng(
                      sEta.stop.point.latitude,
                      sEta.stop.point.longitude,
                    ),
                    width: 110,
                    height: 54,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: sEta.isPassed
                                ? Colors.grey.shade700
                                : (sEta.isNextStop
                                    ? CampusColors.amethyst
                                    : CampusColors.spaceIndigo),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            '${sEta.stop.seq}. ${sEta.etaLabel}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        const SizedBox(height: 2),
                        Icon(
                          sEta.isPassed
                              ? Icons.check_circle_rounded
                              : Icons.location_on_rounded,
                          color: sEta.isNextStop
                              ? CampusColors.pinGold
                              : CampusColors.amethyst,
                          size: 24,
                        ),
                      ],
                    ),
                  );
                }),
                Marker(
                  point: busLatLng,
                  width: 68,
                  height: 68,
                  child: Container(
                    decoration: BoxDecoration(
                      color: CampusColors.spaceIndigo,
                      shape: BoxShape.circle,
                      border: Border.all(color: Colors.white, width: 3),
                      boxShadow: <BoxShadow>[
                        BoxShadow(
                          color: CampusColors.ambientShadow(0.28),
                          blurRadius: 12,
                        ),
                      ],
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: <Widget>[
                        const Icon(
                          Icons.directions_bus_filled_rounded,
                          color: CampusColors.pinGold,
                          size: 22,
                        ),
                        Text(
                          bus.busNumber,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 11,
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

        // Top HUD Banner
        Positioned(
          top: 12,
          left: 12,
          right: 12,
          child: Card(
            elevation: 6,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(20),
            ),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: <Widget>[
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: activeTrip != null
                              ? CampusColors.success.withValues(alpha: 0.15)
                              : CampusColors.blueSlate.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          activeTrip != null
                              ? 'LIVE • ${activeTrip.direction.toUpperCase()} ($speedKmh km/h)'
                              : 'NOT STARTED • ${bus.numberPlate}',
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w800,
                            color: activeTrip != null
                                ? CampusColors.success
                                : CampusColors.blueSlate,
                          ),
                        ),
                      ),
                      if (activeTrip != null)
                        FilterChip(
                          key: const Key('driver_simulate_replay_chip'),
                          selected: unibus.isSimulatingTrip,
                          onSelected: (_) =>
                              unibus.toggleTripSimulation(bus.id),
                          avatar: Icon(
                            unibus.isSimulatingTrip
                                ? Icons.pause_circle_filled_rounded
                                : Icons.play_circle_fill_rounded,
                            size: 16,
                          ),
                          label: Text(
                            unibus.isSimulatingTrip
                                ? 'Simulating GPS'
                                : 'Demo GPS Replay',
                            style: const TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    nextStop != null
                        ? 'Next Stop: ${nextStop.stop.name}'
                        : 'All stops completed!',
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  if (nextStop != null)
                    Text(
                      'ETA: ${nextStop.etaLabel} • ${(nextStop.distanceRemainingMeters / 1000).toStringAsFixed(1)} km remaining',
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: CampusColors.amethyst,
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),

        // Bottom Driver Controls Card
        Positioned(
          left: 12,
          right: 12,
          bottom: 12,
          child: Card(
            elevation: 8,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(24),
            ),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: activeTrip == null
                  ? Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: <Widget>[
                        Text(
                          'Start Bus ${bus.busNumber} Trip',
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 10),
                        SegmentedButton<String>(
                          segments: const <ButtonSegment<String>>[
                            ButtonSegment<String>(
                              value: 'outbound',
                              icon: Icon(Icons.wb_sunny_outlined),
                              label: Text('Outbound (Pick-up)'),
                            ),
                            ButtonSegment<String>(
                              value: 'inbound',
                              icon: Icon(Icons.nights_stay_outlined),
                              label: Text('Inbound (Drop)'),
                            ),
                          ],
                          selected: <String>{_selectedDirection},
                          onSelectionChanged: (s) =>
                              setState(() => _selectedDirection = s.first),
                        ),
                        const SizedBox(height: 12),
                        FilledButton.icon(
                          key: const Key('driver_start_trip_btn'),
                          onPressed: () async {
                            try {
                              await unibus.startTrip(
                                busId: bus.id,
                                driverId: user.id,
                                direction: _selectedDirection,
                              );
                            } catch (e) {
                              if (context.mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(content: Text(e.toString())),
                                );
                              }
                            }
                          },
                          style: FilledButton.styleFrom(
                            minimumSize: const Size(double.infinity, 54),
                            backgroundColor: CampusColors.success,
                          ),
                          icon: const Icon(Icons.play_arrow_rounded, size: 24),
                          label: const Text(
                            'Start Trip & Broadcast Live Location',
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ],
                    )
                  : Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: <Widget>[
                        if (nextStop != null)
                          FilledButton.icon(
                            key: const Key('driver_arrived_stop_btn'),
                            onPressed: () =>
                                unibus.driverMarkNextStopArrived(bus.id),
                            style: FilledButton.styleFrom(
                              minimumSize: const Size(double.infinity, 50),
                              backgroundColor: CampusColors.amethyst,
                            ),
                            icon: const Icon(Icons.where_to_vote_rounded),
                            label: Text(
                              'Arrived at ${nextStop.stop.name}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                        const SizedBox(height: 10),
                        Row(
                          children: <Widget>[
                            Expanded(
                              child: OutlinedButton.icon(
                                key: const Key('driver_report_delay_btn'),
                                onPressed: () =>
                                    _showReportDelaySheet(context, bus),
                                style: OutlinedButton.styleFrom(
                                  minimumSize: const Size(100, 48),
                                ),
                                icon: const Icon(
                                  Icons.warning_amber_rounded,
                                  size: 18,
                                ),
                                label: const Text('Report Delay'),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: FilledButton.tonalIcon(
                                key: const Key('driver_end_trip_btn'),
                                onPressed: () => unibus.endTrip(bus.id),
                                style: FilledButton.styleFrom(
                                  minimumSize: const Size(100, 48),
                                  backgroundColor:
                                      CampusColors.error.withValues(alpha: 0.15),
                                  foregroundColor: CampusColors.error,
                                ),
                                icon: const Icon(Icons.stop_circle_outlined),
                                label: const Text(
                                  'End Trip',
                                  style: TextStyle(fontWeight: FontWeight.w800),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildScheduleAndStopsTab(
    BuildContext context,
    UniBusController unibus,
    Bus? bus,
    BusRoute? route,
    TripEtaSnapshot? snapshot,
  ) {
    if (bus == null || route == null || snapshot == null) {
      return const Center(child: Text('No route assigned.'));
    }
    final schedules = unibus.schedulesForBus(bus.id);

    return ListView(
      padding: const EdgeInsets.all(16),
      children: <Widget>[
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  '${bus.displayLabel} • ${bus.numberPlate}',
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  route.name,
                  style: const TextStyle(
                    fontSize: 13.5,
                    color: CampusColors.blueSlate,
                  ),
                ),
                const Divider(height: 22),
                ...schedules.map((s) {
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: Row(
                      children: <Widget>[
                        Icon(
                          s.direction == 'outbound'
                              ? Icons.wb_sunny_outlined
                              : Icons.nights_stay_outlined,
                          size: 18,
                          color: CampusColors.amethyst,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            s.label,
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        Text(
                          s.formattedStartTime,
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w800,
                            color: CampusColors.amethyst,
                          ),
                        ),
                      ],
                    ),
                  );
                }),
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),
        const Text(
          'Stop Progress Timeline',
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 8),
        ...snapshot.stopEtas.map((sEta) {
          return Card(
            margin: const EdgeInsets.only(bottom: 8),
            child: ListTile(
              leading: CircleAvatar(
                backgroundColor: sEta.isPassed
                    ? CampusColors.success.withValues(alpha: 0.15)
                    : (sEta.isNextStop
                        ? CampusColors.amethyst
                        : CampusColors.lavenderVeil),
                child: sEta.isPassed
                    ? const Icon(
                        Icons.check_rounded,
                        color: CampusColors.success,
                        size: 18,
                      )
                    : Text(
                        '${sEta.stop.seq}',
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          color: sEta.isNextStop
                              ? Colors.white
                              : CampusColors.spaceIndigo,
                        ),
                      ),
              ),
              title: Text(
                sEta.stop.name,
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
              subtitle: Text(
                sEta.scheduledTimeLabel.isNotEmpty
                    ? 'Scheduled: ${sEta.scheduledTimeLabel} • Dwell ${sEta.stop.dwellSec}s'
                    : 'Offset +${sEta.stop.offsetMin} min • Dwell ${sEta.stop.dwellSec}s',
              ),
              trailing: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: sEta.isNextStop
                      ? CampusColors.amethyst
                      : CampusColors.lavenderVeil,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  sEta.etaLabel,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    color: sEta.isNextStop
                        ? Colors.white
                        : CampusColors.spaceIndigo,
                  ),
                ),
              ),
            ),
          );
        }),
      ],
    );
  }

  Widget _buildDriverProfileTab(
    BuildContext context,
    AuthController auth,
    AppUser user,
    DriverProfile? driver,
    Bus? bus,
  ) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: <Widget>[
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    const CircleAvatar(
                      radius: 26,
                      backgroundColor: CampusColors.spaceIndigo,
                      child: Icon(
                        Icons.directions_bus_filled_rounded,
                        color: CampusColors.pinGold,
                        size: 26,
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            user.fullName,
                            style: const TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          Text(
                            'Login ID: ${driver?.loginId ?? user.driverLoginId ?? 'tariq.bus12'}',
                            style: const TextStyle(
                              fontSize: 13,
                              color: CampusColors.blueSlate,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const Divider(height: 24),
                Text(
                  'University: ${user.universityName}',
                  style: const TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'Assigned Bus: ${bus != null ? '${bus.displayLabel} (${bus.numberPlate})' : 'None'}',
                  style: const TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'Contact Phone: ${driver?.contactPhone ?? '+923005112233'}',
                  style: const TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 14),
                Container(
                  key: const Key('driver_no_password_change_notice'),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: CampusColors.lavenderVeil.withValues(alpha: 0.6),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: const Row(
                    children: <Widget>[
                      Icon(
                        Icons.admin_panel_settings_outlined,
                        color: CampusColors.spaceIndigo,
                        size: 20,
                      ),
                      SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'Driver Login IDs and passwords are managed exclusively by your University Transport Admin. Contact your admin to request a credential reset.',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: CampusColors.spaceIndigo,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        FilledButton.icon(
          onPressed: _callAdmin,
          style: FilledButton.styleFrom(
            minimumSize: const Size(double.infinity, 50),
          ),
          icon: const Icon(Icons.call_rounded),
          label: const Text('Call Transport Office'),
        ),
      ],
    );
  }
}
