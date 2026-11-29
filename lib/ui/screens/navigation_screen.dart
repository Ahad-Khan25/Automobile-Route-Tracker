import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:provider/provider.dart';

import '../../core/config.dart';
import '../../state/controllers.dart';
import '../theme/campus_theme.dart';

/// Full-screen Map Navigation Screen matching `11a_nav_start_point_picker`,
/// `11b_nav_active_navigation`, `11c_nav_off_route`, `11d_nav_arrival`,
/// `11e_nav_gps_problem`, and `11f_nav_map_load_failure`.
class ActiveNavigationScreen extends StatefulWidget {
  final Location destination;
  final StartPoint initialStartPoint;

  const ActiveNavigationScreen({
    super.key,
    required this.destination,
    this.initialStartPoint = const StartPoint.current(),
  });

  @override
  State<ActiveNavigationScreen> createState() => _ActiveNavigationScreenState();
}

class _ActiveNavigationScreenState extends State<ActiveNavigationScreen> {
  final MapController _mapController = MapController();
  bool _stepsExpanded = false;
  bool _pickingMapStart = false;
  bool _arrivalDialogShown = false;
  double _currentZoom = 17.5;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      context
          .read<NavigationController>()
          .start(widget.destination, widget.initialStartPoint);
    });
  }

  IconData _iconForManeuver(String maneuver) {
    switch (maneuver) {
      case 'slight_left':
        return Icons.turn_slight_left_rounded;
      case 'left':
        return Icons.turn_left_rounded;
      case 'sharp_left':
        return Icons.turn_sharp_left_rounded;
      case 'slight_right':
        return Icons.turn_slight_right_rounded;
      case 'right':
        return Icons.turn_right_rounded;
      case 'sharp_right':
        return Icons.turn_sharp_right_rounded;
      case 'arrive':
        return Icons.flag_rounded;
      default:
        return Icons.straight_rounded;
    }
  }

  void _recenter(NavState nav) {
    final target = nav.userPosition ?? widget.destination.latLng;
    try {
      _mapController.move(target, _currentZoom);
    } catch (_) {}
  }

  void _zoomBy(double delta, NavState nav) {
    setState(() {
      _currentZoom = (_currentZoom + delta).clamp(13.0, 20.0);
    });
    _recenter(nav);
  }

  void _showStartPointPickerSheet(
    BuildContext context,
    NavigationController navCtrl,
    LocationsController locCtrl,
    UiPreferencesController prefs,
  ) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (ctx) {
        final activeStart = navCtrl.activeStartPoint;
        String startLabel = prefs.tr('My location (GPS)', 'Meri jagah (GPS)');
        if (activeStart is LocationStartPoint) {
          startLabel = activeStart.location.name;
        } else if (activeStart is PointStartPoint) {
          startLabel =
              '${activeStart.point.latitude.toStringAsFixed(4)}, ${activeStart.point.longitude.toStringAsFixed(4)}';
        }

        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Center(
                  child: Container(
                    width: 40,
                    height: 6,
                    decoration: BoxDecoration(
                      color: CampusColors.paleOak,
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: <Widget>[
                    Text(
                      prefs.tr('Plan your route', 'Apna rasta chunein'),
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    IconButton(
                      onPressed: () => Navigator.of(ctx).pop(),
                      style: IconButton.styleFrom(
                        backgroundColor: CampusColors.lavenderVeil,
                      ),
                      icon: const Icon(
                        Icons.close_rounded,
                        color: CampusColors.spaceIndigo,
                        size: 20,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),

                // Stacked A/B fields card (`11a_nav_start_point_picker`)
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: Theme.of(context).cardTheme.color,
                    borderRadius: BorderRadius.circular(20),
                    boxShadow: CampusColors.cardShadow(
                      isDark: prefs.isDark,
                    ),
                  ),
                  child: Row(
                    children: <Widget>[
                      Column(
                        children: <Widget>[
                          Container(
                            width: 24,
                            height: 24,
                            decoration: const BoxDecoration(
                              color: CampusColors.camel,
                              shape: BoxShape.circle,
                            ),
                            alignment: Alignment.center,
                            child: const Text(
                              'A',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: CampusColors.onCamel,
                              ),
                            ),
                          ),
                          Container(
                            width: 2,
                            height: 24,
                            color: CampusColors.paleOak,
                          ),
                          Container(
                            width: 24,
                            height: 24,
                            decoration: const BoxDecoration(
                              color: CampusColors.amethyst,
                              shape: BoxShape.circle,
                            ),
                            alignment: Alignment.center,
                            child: const Text(
                              'B',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: CampusColors.onAmethyst,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Container(
                              width: double.infinity,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 8,
                              ),
                              decoration: BoxDecoration(
                                color: CampusColors.lavenderVeil
                                    .withValues(alpha: 0.65),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: <Widget>[
                                  Text(
                                    prefs.tr(
                                      'Starting point',
                                      'Shuru karne ki jagah',
                                    ),
                                    style: const TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w600,
                                      color: CampusColors.spaceIndigo,
                                    ),
                                  ),
                                  Text(
                                    startLabel,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontSize: 15,
                                      fontWeight: FontWeight.w600,
                                      color: CampusColors.spaceIndigo,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 8),
                            Container(
                              width: double.infinity,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 8,
                              ),
                              decoration: BoxDecoration(
                                color: CampusColors.lightSurface,
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: <Widget>[
                                  Text(
                                    prefs.tr('Destination', 'Manzil'),
                                    style: const TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w600,
                                      color: CampusColors.amethyst,
                                    ),
                                  ),
                                  Text(
                                    widget.destination.name,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontSize: 15,
                                      fontWeight: FontWeight.w600,
                                      color: CampusColors.spaceIndigo,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),

                // Option 1: My location (GPS)
                _StartOptionTile(
                  icon: Icons.my_location_rounded,
                  title: prefs.tr('My location (GPS)', 'Meri jagah (GPS)'),
                  selected: activeStart is CurrentStartPoint,
                  onTap: () {
                    Navigator.of(ctx).pop();
                    navCtrl.start(
                      widget.destination,
                      const StartPoint.current(),
                    );
                  },
                ),
                const SizedBox(height: 10),

                // Option 2: Choose a location
                _StartOptionTile(
                  icon: Icons.search_rounded,
                  title: prefs.tr('Choose a location', 'Koi maqam chunein'),
                  selected: activeStart is LocationStartPoint,
                  onTap: () {
                    Navigator.of(ctx).pop();
                    _showChooseLocationStartModal(context, navCtrl, locCtrl);
                  },
                ),
                const SizedBox(height: 10),

                // Option 3: Pick on map
                _StartOptionTile(
                  icon: Icons.pin_drop_rounded,
                  title: prefs.tr('Pick on map', 'Naqshay par chunein'),
                  selected: activeStart is PointStartPoint,
                  onTap: () {
                    Navigator.of(ctx).pop();
                    setState(() => _pickingMapStart = true);
                  },
                ),
                const SizedBox(height: 18),

                GradientPillButton(
                  label: prefs.tr('Start Navigation', 'Rasta Shuru Karein'),
                  icon: Icons.navigation_rounded,
                  onPressed: () => Navigator.of(ctx).pop(),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  void _showChooseLocationStartModal(
    BuildContext context,
    NavigationController navCtrl,
    LocationsController locCtrl,
  ) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (ctx) {
        final candidates = locCtrl.all
            .where((l) => l.id != widget.destination.id)
            .toList();
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  'Choose Starting point',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: 12),
                Flexible(
                  child: ListView.separated(
                    shrinkWrap: true,
                    itemCount: candidates.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 8),
                    itemBuilder: (_, index) {
                      final loc = candidates[index];
                      return Card(
                        child: ListTile(
                          leading: const CircleAvatar(
                            backgroundColor: CampusColors.lavenderVeil,
                            child: Icon(
                              Icons.place_rounded,
                              color: CampusColors.amethyst,
                            ),
                          ),
                          title: Text(
                            loc.name,
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                          subtitle: Text(
                            [loc.building, loc.floor]
                                .whereType<String>()
                                .where((s) => s.isNotEmpty)
                                .join(' · '),
                          ),
                          onTap: () {
                            Navigator.of(ctx).pop();
                            navCtrl.start(
                              widget.destination,
                              StartPoint.atLocation(loc),
                            );
                          },
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final navCtrl = context.watch<NavigationController>();
    final locCtrl = context.watch<LocationsController>();
    final prefs = context.watch<UiPreferencesController>();
    final nav = navCtrl.nav;

    // Trigger arrival dialog once when status transitions to arrived
    if (nav.status == NavStatus.arrived && !_arrivalDialogShown) {
      _arrivalDialogShown = true;
    } else if (nav.status != NavStatus.arrived) {
      _arrivalDialogShown = false;
    }

    final currentStep = nav.currentStep;
    final etaMinutes = (nav.etaSeconds / 60.0).ceil();
    final stepBadgeText = nav.steps.isEmpty
        ? '${nav.remainingMeters.round()} m'
        : '$etaMinutes min · ${nav.remainingMeters.round()} m · Step ${nav.currentStepIndex + 1} of ${nav.steps.length}';

    return Scaffold(
      body: Stack(
        children: <Widget>[
          // 1. Full-screen FlutterMap with connector, route polyline, user dot & destination pin
          FlutterMap(
            mapController: _mapController,
            options: MapOptions(
              initialCenter: nav.userPosition ?? widget.destination.latLng,
              initialZoom: _currentZoom,
              onTap: (tapPosition, latLng) {
                if (_pickingMapStart) {
                  setState(() => _pickingMapStart = false);
                  navCtrl.start(
                    widget.destination,
                    StartPoint.atPoint(latLng),
                  );
                }
              },
            ),
            children: <Widget>[
              TileLayer(
                urlTemplate: kOsmTileUrl,
                userAgentPackageName: kUserAgentPackageName,
                errorTileCallback: (tile, error, stackTrace) {
                  // Silently handled so offline map tile failures never crash
                },
              ),
              // Dashed Connector from custom/GPS start point to nearest route point
              if (nav.connector.length >= 2)
                PolylineLayer(
                  polylines: <Polyline>[
                    Polyline(
                      points: nav.connector,
                      color: CampusColors.amethyst,
                      strokeWidth: 5.0,
                      pattern: StrokePattern.dashed(
                        segments: const <double>[10, 8],
                      ),
                    ),
                  ],
                ),
              // Main Amethyst Route Polyline
              if (nav.path.length >= 2)
                PolylineLayer(
                  polylines: <Polyline>[
                    Polyline(
                      points: nav.path,
                      color: CampusColors.amethyst,
                      strokeWidth: 7.0,
                      borderColor: Colors.white.withValues(alpha: 0.7),
                      borderStrokeWidth: 2.0,
                    ),
                  ],
                ),
              // Markers: User Position Dot & Destination Pin
              MarkerLayer(
                markers: <Marker>[
                  if (nav.userPosition != null)
                    Marker(
                      point: nav.userPosition!,
                      width: 48,
                      height: 48,
                      child: Stack(
                        alignment: Alignment.center,
                        children: <Widget>[
                          Container(
                            width: 36,
                            height: 36,
                            decoration: BoxDecoration(
                              color: CampusColors.amethyst
                                  .withValues(alpha: 0.25),
                              shape: BoxShape.circle,
                            ),
                          ),
                          Container(
                            width: 16,
                            height: 16,
                            decoration: BoxDecoration(
                              color: CampusColors.deepNavy,
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: Colors.white,
                                width: 2.5,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  Marker(
                    point: widget.destination.latLng,
                    width: 150,
                    height: 76,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: CampusColors.spaceIndigo,
                            borderRadius: BorderRadius.circular(999),
                            boxShadow: const <BoxShadow>[
                              BoxShadow(
                                color: Color(0x332E294E),
                                blurRadius: 12,
                                offset: Offset(0, 4),
                              ),
                            ],
                          ),
                          child: Text(
                            widget.destination.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: CampusColors.onSpaceIndigo,
                            ),
                          ),
                        ),
                        const SizedBox(height: 4),
                        Container(
                          width: 36,
                          height: 36,
                          decoration: const BoxDecoration(
                            color: CampusColors.camel,
                            shape: BoxShape.circle,
                            boxShadow: <BoxShadow>[
                              BoxShadow(
                                color: Color(0x382E294E),
                                blurRadius: 12,
                                offset: Offset(0, 4),
                              ),
                            ],
                          ),
                          child: const Icon(
                            Icons.location_on_rounded,
                            color: CampusColors.onCamel,
                            size: 20,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ],
          ),

          // 2. Floating Top Instruction Header + Simulation & Language Chips (`11b_nav_active_navigation`)
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: CampusColors.spaceIndigo,
                      borderRadius: BorderRadius.circular(20),
                      boxShadow: const <BoxShadow>[
                        BoxShadow(
                          color: Color(0x382E294E),
                          blurRadius: 24,
                          offset: Offset(0, 8),
                        ),
                      ],
                    ),
                    child: Row(
                      children: <Widget>[
                        Container(
                          width: 48,
                          height: 48,
                          decoration: BoxDecoration(
                            color: CampusColors.amethyst,
                            borderRadius: BorderRadius.circular(14),
                          ),
                          alignment: Alignment.center,
                          child: Icon(
                            _iconForManeuver(
                              currentStep?.maneuver ?? 'straight',
                            ),
                            color: CampusColors.onAmethyst,
                            size: 28,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Text(
                                currentStep != null
                                    ? prefs.tr(
                                        'In ${currentStep.distanceMeters.round()} m',
                                        '${currentStep.distanceMeters.round()} m baad',
                                      )
                                    : prefs.tr('Active Route', 'Rasta Jari'),
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w500,
                                  color: CampusColors.lavenderVeil,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                currentStep?.text ??
                                    'Follow the highlighted route to ${widget.destination.name}',
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 17,
                                  fontWeight: FontWeight.w600,
                                  color: CampusColors.onSpaceIndigo,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        IconButton(
                          onPressed: () {
                            navCtrl.stop();
                            Navigator.of(context).pop();
                          },
                          style: IconButton.styleFrom(
                            backgroundColor: Colors.white.withValues(
                              alpha: 0.15,
                            ),
                            minimumSize: const Size(44, 44),
                          ),
                          icon: const Icon(
                            Icons.close_rounded,
                            color: CampusColors.onSpaceIndigo,
                            size: 20,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),

                  // Simulate walk, Starting point & Roman Urdu chips
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: <Widget>[
                      _FloatingMapChip(
                        icon: Icons.directions_walk_rounded,
                        label: nav.simulated
                            ? prefs.tr('Stop simulation', 'Simulation rokein')
                            : prefs.tr('Simulate walk', 'Simulate chalayein'),
                        active: nav.simulated,
                        onTap: () => navCtrl.setSimulation(!nav.simulated),
                      ),
                      _FloatingMapChip(
                        icon: Icons.edit_location_alt_rounded,
                        label: prefs.tr(
                          'Starting point',
                          'Shuru ki jagah',
                        ),
                        active: _pickingMapStart,
                        onTap: () => _showStartPointPickerSheet(
                          context,
                          navCtrl,
                          locCtrl,
                          prefs,
                        ),
                      ),
                      _FloatingMapChip(
                        icon: Icons.translate_rounded,
                        label: prefs.isRomanUrdu ? 'English' : 'Roman Urdu',
                        active: prefs.isRomanUrdu,
                        onTap: () => prefs.toggleRomanUrdu(),
                      ),
                    ],
                  ),

                  // Map tap instruction banner when picking start point on map
                  if (_pickingMapStart) ...<Widget>[
                    const SizedBox(height: 10),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: CampusColors.amethyst,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Row(
                        children: <Widget>[
                          const Icon(
                            Icons.touch_app_rounded,
                            color: Colors.white,
                            size: 18,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              prefs.tr(
                                'Tap anywhere on the map to set your Starting point',
                                'Apni Starting point chunnay ke liye naqshay par tap karein',
                              ),
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: Colors.white,
                              ),
                            ),
                          ),
                          TextButton(
                            onPressed: () =>
                                setState(() => _pickingMapStart = false),
                            child: const Text(
                              'Cancel',
                              style: TextStyle(
                                fontSize: 12,
                                color: Colors.white,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],

                  // Off-route banner (`11c_nav_off_route`)
                  if (nav.offRoute) ...<Widget>[
                    const SizedBox(height: 10),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: CampusColors.camel,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Row(
                        children: <Widget>[
                          const Icon(
                            Icons.warning_amber_rounded,
                            color: CampusColors.onCamel,
                            size: 20,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              nav.message ??
                                  prefs.tr(
                                    'You are off-route. Recalculating path...',
                                    'Aap rastay se hat gaye hain. Naya rasta ban raha hai...',
                                  ),
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: CampusColors.onCamel,
                              ),
                            ),
                          ),
                          TextButton(
                            onPressed: () => navCtrl.recalculate(),
                            child: const Text(
                              'Recalculate',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: CampusColors.onCamel,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],

                  // GPS Permission / Location Services Disabled Banner (`11e_nav_gps_problem`)
                  if (navCtrl.needsLocationAccess && !nav.simulated) ...<Widget>[
                    const SizedBox(height: 10),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: CampusColors.lightSurfaceCard,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: CampusColors.camel,
                          width: 1.5,
                        ),
                        boxShadow: CampusColors.cardShadow(),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Row(
                            children: <Widget>[
                              const Icon(
                                Icons.location_disabled_rounded,
                                color: CampusColors.error,
                                size: 20,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  navCtrl.permissionMessage ??
                                      'Location access is required for live GPS guidance.',
                                  style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                    color: CampusColors.spaceIndigo,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Wrap(
                            spacing: 8,
                            runSpacing: 6,
                            children: <Widget>[
                              FilledButton.tonalIcon(
                                onPressed: () =>
                                    navCtrl.requestOrOpenLocationSettings(),
                                icon: const Icon(
                                  Icons.settings_rounded,
                                  size: 16,
                                ),
                                label: Text(
                                  prefs.tr(
                                    'Open Phone Settings',
                                    'Phone Settings Kholein',
                                  ),
                                  style: const TextStyle(fontSize: 12),
                                ),
                              ),
                              OutlinedButton.icon(
                                onPressed: () => navCtrl.setSimulation(true),
                                icon: const Icon(
                                  Icons.directions_walk_rounded,
                                  size: 16,
                                ),
                                label: Text(
                                  prefs.tr(
                                    'Use Simulation',
                                    'Simulation Chalayein',
                                  ),
                                  style: const TextStyle(fontSize: 12),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),

          // 3. Floating Right Map Controls (Recenter, Zoom In, Zoom Out)
          Positioned(
            right: 16,
            bottom: _stepsExpanded ? 340 : 230,
            child: Column(
              children: <Widget>[
                _CircleMapButton(
                  icon: Icons.my_location_rounded,
                  tooltip: 'Recenter',
                  onTap: () => _recenter(nav),
                ),
                const SizedBox(height: 8),
                _CircleMapButton(
                  icon: Icons.add_rounded,
                  tooltip: 'Zoom in',
                  onTap: () => _zoomBy(1.0, nav),
                ),
                const SizedBox(height: 8),
                _CircleMapButton(
                  icon: Icons.remove_rounded,
                  tooltip: 'Zoom out',
                  onTap: () => _zoomBy(-1.0, nav),
                ),
              ],
            ),
          ),

          // 4. Expandable Bottom Sheet (`11b_nav_active_navigation`)
          Align(
            alignment: Alignment.bottomCenter,
            child: Container(
              width: double.infinity,
              constraints: BoxConstraints(
                maxHeight: _stepsExpanded ? 380 : 220,
              ),
              decoration: BoxDecoration(
                color: Theme.of(context).scaffoldBackgroundColor,
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(28),
                ),
                boxShadow: const <BoxShadow>[
                  BoxShadow(
                    color: Color(0x332E294E),
                    blurRadius: 24,
                    offset: Offset(0, -6),
                  ),
                ],
              ),
              child: SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 10, 20, 14),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Center(
                        child: Container(
                          width: 40,
                          height: 6,
                          decoration: BoxDecoration(
                            color: CampusColors.paleOak,
                            borderRadius: BorderRadius.circular(999),
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: <Widget>[
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 3,
                                  ),
                                  decoration: BoxDecoration(
                                    color: CampusColors.lavenderVeil,
                                    borderRadius: BorderRadius.circular(999),
                                  ),
                                  child: Text(
                                    stepBadgeText,
                                    style: const TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                      color: CampusColors.spaceIndigo,
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  widget.destination.name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style:
                                      Theme.of(context).textTheme.titleLarge,
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          TextButton.icon(
                            onPressed: () {
                              setState(
                                () => _stepsExpanded = !_stepsExpanded,
                              );
                            },
                            style: TextButton.styleFrom(
                              backgroundColor: CampusColors.lavenderVeil,
                              foregroundColor: CampusColors.spaceIndigo,
                              minimumSize: const Size(88, 44),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(999),
                              ),
                            ),
                            icon: Text(
                              prefs.tr('Steps', 'Qadam'),
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            label: Icon(
                              _stepsExpanded
                                  ? Icons.expand_more_rounded
                                  : Icons.expand_less_rounded,
                              size: 18,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Flexible(
                        child: ListView.separated(
                          shrinkWrap: true,
                          itemCount: _stepsExpanded
                              ? nav.steps.length
                              : (nav.steps.length > 2 ? 2 : nav.steps.length),
                          separatorBuilder: (_, _) =>
                              const SizedBox(height: 6),
                          itemBuilder: (_, idx) {
                            final stepIndex = _stepsExpanded
                                ? idx
                                : (nav.currentStepIndex + idx).clamp(
                                    0,
                                    nav.steps.length - 1,
                                  );
                            final step = nav.steps[stepIndex];
                            final isCurrent =
                                stepIndex == nav.currentStepIndex;
                            return Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 8,
                              ),
                              decoration: BoxDecoration(
                                color: isCurrent
                                    ? CampusColors.lavenderVeil
                                        .withValues(alpha: 0.75)
                                    : Colors.transparent,
                                borderRadius: BorderRadius.circular(14),
                              ),
                              child: Row(
                                children: <Widget>[
                                  Container(
                                    width: 26,
                                    height: 26,
                                    decoration: BoxDecoration(
                                      color: isCurrent
                                          ? CampusColors.amethyst
                                          : CampusColors.lightSurfaceCard,
                                      shape: BoxShape.circle,
                                      border: isCurrent
                                          ? null
                                          : Border.all(
                                              color: CampusColors.lightOutline,
                                            ),
                                    ),
                                    alignment: Alignment.center,
                                    child: Text(
                                      '${stepIndex + 1}',
                                      style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                        color: isCurrent
                                            ? CampusColors.onAmethyst
                                            : CampusColors.blueSlate,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Icon(
                                    _iconForManeuver(step.maneuver),
                                    size: 20,
                                    color: isCurrent
                                        ? CampusColors.amethyst
                                        : CampusColors.blueSlate,
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      step.text,
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 13,
                                        fontWeight: isCurrent
                                            ? FontWeight.w600
                                            : FontWeight.w400,
                                        color: isCurrent
                                            ? CampusColors.spaceIndigo
                                            : CampusColors.blueSlate,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Text(
                                    '${step.distanceMeters.round()} m',
                                    style: const TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w500,
                                      color: CampusColors.blueSlate,
                                    ),
                                  ),
                                ],
                              ),
                            );
                          },
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),

          // 5. Arrival Celebration Dialog (`11d_nav_arrival`)
          if (nav.status == NavStatus.arrived && _arrivalDialogShown)
            Container(
              color: CampusColors.prussianBlue.withValues(alpha: 0.45),
              alignment: Alignment.center,
              padding: const EdgeInsets.all(24),
              child: Container(
                width: double.infinity,
                constraints: const BoxConstraints(maxWidth: 360),
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  color: Theme.of(context).cardTheme.color,
                  borderRadius: BorderRadius.circular(24),
                  boxShadow: const <BoxShadow>[
                    BoxShadow(
                      color: Color(0x402E294E),
                      blurRadius: 28,
                      offset: Offset(0, 10),
                    ),
                  ],
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Container(
                      width: 88,
                      height: 88,
                      decoration: BoxDecoration(
                        color: CampusColors.success.withValues(alpha: 0.16),
                        borderRadius: BorderRadius.circular(24),
                      ),
                      alignment: Alignment.center,
                      child: const Icon(
                        Icons.celebration_rounded,
                        size: 48,
                        color: CampusColors.success,
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      prefs.tr('You have arrived!', 'Aap manzil par pohanch gaye!'),
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    const SizedBox(height: 6),
                    Text(
                      widget.destination.name,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                        color: CampusColors.amethyst,
                      ),
                    ),
                    if (widget.destination.building != null ||
                        widget.destination.floor != null ||
                        widget.destination.roomNumber != null) ...<Widget>[
                      const SizedBox(height: 4),
                      Text(
                        [
                          widget.destination.building,
                          widget.destination.floor,
                          widget.destination.roomNumber,
                        ]
                            .whereType<String>()
                            .where((s) => s.isNotEmpty)
                            .join(' · '),
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontSize: 13,
                          color: CampusColors.blueSlate,
                        ),
                      ),
                    ],
                    const SizedBox(height: 20),
                    GradientPillButton(
                      label: prefs.tr('Finish Navigation', 'Mukammal Karein'),
                      icon: Icons.check_circle_outline_rounded,
                      onPressed: () {
                        navCtrl.stop();
                        Navigator.of(context).pop();
                      },
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _FloatingMapChip extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool active;
  final VoidCallback onTap;

  const _FloatingMapChip({
    required this.icon,
    required this.label,
    required this.active,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: active ? CampusColors.amethyst : CampusColors.lightSurfaceCard,
      borderRadius: BorderRadius.circular(999),
      elevation: 3,
      shadowColor: const Color(0x262E294E),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(999),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Icon(
                icon,
                size: 16,
                color: active
                    ? CampusColors.onAmethyst
                    : CampusColors.amethyst,
              ),
              const SizedBox(width: 6),
              Text(
                label,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: active
                      ? CampusColors.onAmethyst
                      : CampusColors.spaceIndigo,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CircleMapButton extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;

  const _CircleMapButton({
    required this.icon,
    required this.tooltip,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: CampusColors.lightSurfaceCard,
      shape: const CircleBorder(),
      elevation: 4,
      shadowColor: const Color(0x292E294E),
      child: InkWell(
        onTap: onTap,
        customBorder: const CircleBorder(),
        child: Tooltip(
          message: tooltip,
          child: SizedBox(
            width: 48,
            height: 48,
            child: Icon(
              icon,
              size: 22,
              color: CampusColors.spaceIndigo,
            ),
          ),
        ),
      ),
    );
  }
}

class _StartOptionTile extends StatelessWidget {
  final IconData icon;
  final String title;
  final bool selected;
  final VoidCallback onTap;

  const _StartOptionTile({
    required this.icon,
    required this.title,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        constraints: const BoxConstraints(minHeight: 48),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(
          color: selected
              ? CampusColors.lavenderVeil
              : CampusColors.lightSurfaceCard,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: selected
                ? CampusColors.amethyst
                : CampusColors.lightOutline,
            width: selected ? 2.0 : 1.0,
          ),
        ),
        child: Row(
          children: <Widget>[
            Icon(
              icon,
              size: 22,
              color: selected
                  ? CampusColors.amethyst
                  : CampusColors.blueSlate,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                title,
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
                  color: CampusColors.spaceIndigo,
                ),
              ),
            ),
            Icon(
              selected
                  ? Icons.check_circle_rounded
                  : Icons.chevron_right_rounded,
              size: 20,
              color: selected
                  ? CampusColors.amethyst
                  : CampusColors.blueSlate,
            ),
          ],
        ),
      ),
    );
  }
}
