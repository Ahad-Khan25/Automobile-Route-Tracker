import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:provider/provider.dart';

import '../../core/constants.dart';
import '../../state/controllers.dart';
import '../theme/campus_theme.dart';

/// Full-Screen Interactive Fleet / Bus Map Screen (`FullScreenBusMapScreen`)
///
/// Opens whenever a Student, Driver, or Admin taps on any map preview or
/// "Full Screen Map" button.
/// - For **Admin**: displays ALL filtered buses and ALL their route polylines
///   simultaneously in distinct vivid colors, with stop markers, status chips,
///   and tap-to-focus details.
/// - For **Student / Driver**: displays their assigned bus route polyline, all
///   ordered stops with live ETA badges, and live animated bus position.
class FullScreenBusMapScreen extends StatefulWidget {
  const FullScreenBusMapScreen({
    super.key,
    required this.title,
    this.singleBusId,
  });

  final String title;
  final String? singleBusId;

  static void open(
    BuildContext context, {
    required String title,
    String? singleBusId,
  }) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => FullScreenBusMapScreen(
          title: title,
          singleBusId: singleBusId,
        ),
      ),
    );
  }

  @override
  State<FullScreenBusMapScreen> createState() => _FullScreenBusMapScreenState();
}

class _FullScreenBusMapScreenState extends State<FullScreenBusMapScreen> {
  final MapController _mapController = MapController();

  static const List<Color> _routePalette = <Color>[
    CampusColors.amethyst,
    Color(0xFF0EA5E9),
    Color(0xFF10B981),
    Color(0xFFF59E0B),
    Color(0xFFEC4899),
    Color(0xFF6366F1),
  ];

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthController>();
    final unibus = context.watch<UniBusController>();
    final orgId = auth.currentUniversityId;
    final org = unibus.organizationById(orgId);

    final List<Bus> busesToRender;
    if (widget.singleBusId != null) {
      final b = unibus.busById(widget.singleBusId);
      busesToRender = b != null ? <Bus>[b] : const <Bus>[];
    } else {
      busesToRender = unibus.filteredFleetBusesForOrg(orgId);
    }

    LatLng initialCenter = org?.center ?? const LatLng(33.7463, 72.7859);
    if (busesToRender.isNotEmpty) {
      final snap = unibus.computeEtaSnapshotForBus(busesToRender.first.id);
      initialCenter = LatLng(
        snap.snappedPoint.latitude,
        snap.snappedPoint.longitude,
      );
    }

    final polylines = <Polyline>[];
    final markers = <Marker>[];

    for (int i = 0; i < busesToRender.length; i++) {
      final bus = busesToRender[i];
      final color = _routePalette[i % _routePalette.length];
      final route = unibus.routeForBus(bus.id);
      final snap = unibus.computeEtaSnapshotForBus(bus.id);
      final pts =
          route?.polylineForDirection(snap.direction) ?? const <LatLng>[];

      if (pts.length >= 2) {
        polylines.add(
          Polyline(
            points: pts,
            strokeWidth: 5.5,
            color: color,
          ),
        );
      }

      for (final sEta in snap.stopEtas) {
        markers.add(
          Marker(
            point: LatLng(
              sEta.stop.point.latitude,
              sEta.stop.point.longitude,
            ),
            width: 108,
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
                    color: color,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    'B${bus.busNumber}•${sEta.stop.seq}: ${sEta.etaLabel}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 9.5,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                Icon(
                  Icons.location_on_rounded,
                  color: color,
                  size: 22,
                ),
              ],
            ),
          ),
        );
      }

      final busPt = LatLng(
        snap.snappedPoint.latitude,
        snap.snappedPoint.longitude,
      );
      markers.add(
        Marker(
          point: busPt,
          width: 78,
          height: 64,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 8,
                  vertical: 3,
                ),
                decoration: BoxDecoration(
                  color: color,
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: Colors.white, width: 2),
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
                size: 26,
              ),
            ],
          ),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.title),
        actions: <Widget>[
          IconButton(
            tooltip: 'Re-center map',
            onPressed: () => _mapController.move(initialCenter, 12.2),
            icon: const Icon(Icons.my_location_rounded),
          ),
        ],
      ),
      body: Stack(
        children: <Widget>[
          FlutterMap(
            mapController: _mapController,
            options: MapOptions(
              initialCenter: initialCenter,
              initialZoom: widget.singleBusId != null ? 12.6 : 11.4,
            ),
            children: <Widget>[
              TileLayer(
                urlTemplate: kOsmTileUrl,
                userAgentPackageName: kUserAgentPackageName,
              ),
              if (polylines.isNotEmpty) PolylineLayer(polylines: polylines),
              if (markers.isNotEmpty) MarkerLayer(markers: markers),
            ],
          ),
          // Legend card at the bottom showing all simultaneously rendered bus routes
          if (busesToRender.isNotEmpty)
            Positioned(
              left: 14,
              right: 14,
              bottom: 18,
              child: Card(
                elevation: 8,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: List<Widget>.generate(busesToRender.length, (i) {
                        final bus = busesToRender[i];
                        final color = _routePalette[i % _routePalette.length];
                        final snap = unibus.computeEtaSnapshotForBus(bus.id);
                        return Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: ActionChip(
                            avatar: CircleAvatar(
                              backgroundColor: color,
                              radius: 8,
                            ),
                            label: Text(
                              'Bus ${bus.busNumber} (${bus.numberPlate}) • ${snap.nextStop != null ? '${snap.nextStop!.stop.name}: ${snap.nextStop!.etaLabel}' : 'Scheduled'}',
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            onPressed: () {
                              _mapController.move(
                                LatLng(
                                  snap.snappedPoint.latitude,
                                  snap.snappedPoint.longitude,
                                ),
                                13.5,
                              );
                            },
                          ),
                        );
                      }),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// inDrive / Google Maps-inspired Interactive Location Search & Pin-Mover
/// Widget (`InDriveMapPinPicker`).
///
/// Features:
/// - Built-in live Place Search bar (queries OpenStreetMap Nominatim + offline
///   Pakistan GT Road / Islamabad / Rawalpindi / Wah / Taxila landmarks fallback)
/// - Pan/drag the map smoothly under a fixed center target pin OR tap anywhere
///   to move the marker physically, just like inDrive's pickup pin selector.
/// - One-tap "Expand to Full Screen Map" button so the admin can fine-tune the
///   stop pin on a full-screen canvas.
class InDriveMapPinPicker extends StatefulWidget {
  const InDriveMapPinPicker({
    super.key,
    required this.initialCenter,
    required this.onPinMoved,
    this.onSuggestedNameSelected,
    this.height = 245,
  });

  final LatLng initialCenter;
  final ValueChanged<LatLng> onPinMoved;
  final ValueChanged<String>? onSuggestedNameSelected;
  final double height;

  @override
  State<InDriveMapPinPicker> createState() => _InDriveMapPinPickerState();
}

class _InDriveMapPinPickerState extends State<InDriveMapPinPicker> {
  final MapController _mapCtrl = MapController();
  final TextEditingController _searchCtrl = TextEditingController();
  late LatLng _pinPosition = widget.initialCenter;
  bool _searching = false;
  List<({String name, LatLng point})> _searchResults =
      const <({String name, LatLng point})>[];

  static const List<({String name, LatLng point})> _builtInLandmarks =
      <({String name, LatLng point})>[
    (
      name: 'COMSATS Wah Campus Main Gate, GT Road Wah Cantt',
      point: LatLng(33.7836, 72.7231),
    ),
    (
      name: 'Wah Cantt Barrier 2 / Anwar Chowk Stop',
      point: LatLng(33.7660, 72.7580),
    ),
    (
      name: 'POF Hotel / Aslam Market Stop, Wah Cantt',
      point: LatLng(33.7685, 72.7511),
    ),
    (
      name: 'Taxila Underpass Chowk, GT Road Taxila',
      point: LatLng(33.7463, 72.7859),
    ),
    (
      name: 'Margalla / Sangjani Toll Plaza Stop, GT Road',
      point: LatLng(33.6948, 72.8451),
    ),
    (
      name: 'Tarnol Phatak Bus Stop, Rawalpindi/Islamabad',
      point: LatLng(33.6520, 72.9106),
    ),
    (
      name: 'Golra Morr Chowk Stop, Islamabad',
      point: LatLng(33.6610, 72.9610),
    ),
    (
      name: 'G-11 Markaz Bus Stop, Islamabad',
      point: LatLng(33.6685, 72.9980),
    ),
    (
      name: 'FAST-NUCES H-11/4 Main Gate, Islamabad',
      point: LatLng(33.6565, 73.0155),
    ),
    (
      name: 'Kashmir Highway I-9 / I-10 Stop, Islamabad',
      point: LatLng(33.6695, 73.0410),
    ),
    (
      name: 'Faizabad Interchange Bus Stop, Islamabad/Rawalpindi',
      point: LatLng(33.6642, 73.0815),
    ),
    (
      name: 'Chour Chowk GT Road Stop, Rawalpindi',
      point: LatLng(33.6167, 72.9994),
    ),
    (
      name: 'Saddar GPO Bus Terminal, Rawalpindi',
      point: LatLng(33.5973, 73.0479),
    ),
    (
      name: 'Hasan Abdal Cadet College Chowk, GT Road',
      point: LatLng(33.8195, 72.6890),
    ),
    (
      name: 'Lawrencepur GT Road Stop, Attock',
      point: LatLng(33.8290, 72.5150),
    ),
    (
      name: 'Kamra Morr Bus Terminal, Attock',
      point: LatLng(33.8333, 72.4350),
    ),
  ];

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _searchPlaces(String rawQuery) async {
    final q = rawQuery.trim();
    if (q.isEmpty) {
      setState(() => _searchResults = const <({String name, LatLng point})>[]);
      return;
    }

    final lower = q.toLowerCase();
    final localMatches = _builtInLandmarks
        .where((l) => l.name.toLowerCase().contains(lower))
        .toList();

    setState(() {
      _searching = true;
      _searchResults = localMatches;
    });

    try {
      final client = HttpClient()
        ..connectionTimeout = const Duration(seconds: 4);
      final uri = Uri.parse(
        'https://nominatim.openstreetmap.org/search?format=json&limit=5&countrycodes=pk&q=${Uri.encodeQueryComponent(q)}',
      );
      final req = await client.getUrl(uri);
      req.headers.set('User-Agent', 'UniBus/1.0 (io.supabase.unibus)');
      final resp = await req.close();
      if (resp.statusCode == 200) {
        final body = await resp.transform(utf8.decoder).join();
        final decoded = jsonDecode(body);
        if (decoded is List) {
          final remote = <({String name, LatLng point})>[];
          for (final item in decoded) {
            if (item is Map) {
              final lat = double.tryParse((item['lat'] ?? '').toString());
              final lon = double.tryParse((item['lon'] ?? '').toString());
              final disp = (item['display_name'] ?? '').toString();
              if (lat != null && lon != null && disp.isNotEmpty) {
                remote.add((name: disp, point: LatLng(lat, lon)));
              }
            }
          }
          if (mounted && remote.isNotEmpty) {
            setState(() {
              _searchResults = <({String name, LatLng point})>[
                ...localMatches,
                ...remote,
              ];
            });
          }
        }
      }
      client.close(force: false);
    } catch (_) {
      // Keep local landmark matches if offline
    } finally {
      if (mounted) {
        setState(() => _searching = false);
      }
    }
  }

  void _movePinTo(LatLng target, {String? suggestedName, bool moveCamera = true}) {
    setState(() {
      _pinPosition = target;
      _searchResults = const <({String name, LatLng point})>[];
    });
    if (moveCamera) {
      try {
        _mapCtrl.move(target, 16.5);
      } catch (_) {}
    }
    widget.onPinMoved(target);
    if (suggestedName != null && widget.onSuggestedNameSelected != null) {
      final shortName = suggestedName.split(',').first.trim();
      widget.onSuggestedNameSelected!(shortName);
    }
  }

  Future<void> _openFullScreenPinMover() async {
    final result = await Navigator.of(context).push<({LatLng point, String? name})>(
      MaterialPageRoute<({LatLng point, String? name})>(
        builder: (_) => _FullScreenInDrivePinPickerScreen(
          initialPoint: _pinPosition,
        ),
      ),
    );
    if (result != null && mounted) {
      _movePinTo(result.point, suggestedName: result.name);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        // inDrive-style Place Search Bar
        TextField(
          key: const Key('indrive_place_search_field'),
          controller: _searchCtrl,
          textInputAction: TextInputAction.search,
          onChanged: (v) {
            final lower = v.trim().toLowerCase();
            if (lower.isEmpty) {
              setState(
                () => _searchResults = const <({String name, LatLng point})>[],
              );
            } else {
              setState(() {
                _searchResults = _builtInLandmarks
                    .where((l) => l.name.toLowerCase().contains(lower))
                    .toList();
              });
            }
          },
          onSubmitted: _searchPlaces,
          decoration: InputDecoration(
            hintText: 'Search bus stop on map (e.g. Taxila, Tarnol, Saddar, Gate)…',
            prefixIcon: const Icon(
              Icons.search_rounded,
              color: CampusColors.amethyst,
            ),
            suffixIcon: _searching
                ? const Padding(
                    padding: EdgeInsets.all(12),
                    child: SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                  )
                : IconButton(
                    tooltip: 'Search Map',
                    onPressed: () => _searchPlaces(_searchCtrl.text),
                    icon: const Icon(Icons.travel_explore_rounded),
                  ),
          ),
        ),
        if (_searchResults.isNotEmpty) ...<Widget>[
          const SizedBox(height: 6),
          Container(
            constraints: const BoxConstraints(maxHeight: 165),
            decoration: BoxDecoration(
              color: Theme.of(context).cardColor,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: CampusColors.paleOak),
            ),
            child: ListView.separated(
              shrinkWrap: true,
              itemCount: _searchResults.length,
              separatorBuilder: (_, _) => const Divider(height: 1),
              itemBuilder: (ctx, i) {
                final item = _searchResults[i];
                return ListTile(
                  dense: true,
                  leading: const Icon(
                    Icons.location_on_rounded,
                    color: CampusColors.amethyst,
                    size: 20,
                  ),
                  title: Text(
                    item.name,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  subtitle: Text(
                    '${item.point.latitude.toStringAsFixed(5)}, ${item.point.longitude.toStringAsFixed(5)}',
                    style: const TextStyle(fontSize: 11),
                  ),
                  onTap: () {
                    _searchCtrl.text = item.name.split(',').first;
                    _movePinTo(item.point, suggestedName: item.name);
                  },
                );
              },
            ),
          ),
        ],
        const SizedBox(height: 10),
        // Interactive Map with inDrive-style Center Pin + Drag/Pan + Full-Screen button
        ClipRRect(
          borderRadius: BorderRadius.circular(18),
          child: SizedBox(
            height: widget.height,
            child: Stack(
              children: <Widget>[
                FlutterMap(
                  mapController: _mapCtrl,
                  options: MapOptions(
                    initialCenter: _pinPosition,
                    initialZoom: 15.8,
                    onTap: (_, latLng) =>
                        _movePinTo(latLng, moveCamera: false),
                    onPositionChanged: (camera, hasGesture) {
                      if (hasGesture) {
                        setState(() => _pinPosition = camera.center);
                        widget.onPinMoved(camera.center);
                      }
                    },
                  ),
                  children: <Widget>[
                    TileLayer(
                      urlTemplate: kOsmTileUrl,
                      userAgentPackageName: kUserAgentPackageName,
                    ),
                    MarkerLayer(
                      markers: <Marker>[
                        Marker(
                          point: _pinPosition,
                          width: 54,
                          height: 54,
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: <Widget>[
                              Container(
                                padding: const EdgeInsets.all(6),
                                decoration: const BoxDecoration(
                                  color: CampusColors.amethyst,
                                  shape: BoxShape.circle,
                                  boxShadow: <BoxShadow>[
                                    BoxShadow(
                                      color: Color(0x442E294E),
                                      blurRadius: 10,
                                      offset: Offset(0, 4),
                                    ),
                                  ],
                                ),
                                child: const Icon(
                                  Icons.directions_bus_filled_rounded,
                                  color: Colors.white,
                                  size: 20,
                                ),
                              ),
                              Container(
                                width: 6,
                                height: 6,
                                decoration: const BoxDecoration(
                                  color: CampusColors.spaceIndigo,
                                  shape: BoxShape.circle,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
                // Top-left helper pill: "Drag map or tap to move stop pin"
                Positioned(
                  top: 10,
                  left: 10,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: CampusColors.spaceIndigo.withValues(alpha: 0.86),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        Icon(
                          Icons.open_with_rounded,
                          color: CampusColors.pinGold,
                          size: 14,
                        ),
                        SizedBox(width: 5),
                        Text(
                          'Drag map or tap to move stop pin',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                // Bottom-right "Full Screen Map" button
                Positioned(
                  right: 10,
                  bottom: 10,
                  child: FilledButton.icon(
                    key: const Key('indrive_fullscreen_pin_btn'),
                    onPressed: _openFullScreenPinMover,
                    style: FilledButton.styleFrom(
                      backgroundColor: CampusColors.spaceIndigo,
                      foregroundColor: Colors.white,
                      minimumSize: const Size(120, 40),
                    ),
                    icon: const Icon(Icons.fullscreen_rounded, size: 18),
                    label: const Text(
                      'Full Screen Pin Picker',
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
      ],
    );
  }
}

class _FullScreenInDrivePinPickerScreen extends StatefulWidget {
  const _FullScreenInDrivePinPickerScreen({required this.initialPoint});

  final LatLng initialPoint;

  @override
  State<_FullScreenInDrivePinPickerScreen> createState() =>
      _FullScreenInDrivePinPickerScreenState();
}

class _FullScreenInDrivePinPickerScreenState
    extends State<_FullScreenInDrivePinPickerScreen> {
  late LatLng _selected = widget.initialPoint;
  String? _selectedName;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Move Bus Stop Pin (inDrive Mode)'),
      ),
      body: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Expanded(
              child: InDriveMapPinPicker(
                initialCenter: widget.initialPoint,
                height: MediaQuery.sizeOf(context).height * 0.64,
                onPinMoved: (pt) => setState(() => _selected = pt),
                onSuggestedNameSelected: (name) =>
                    setState(() => _selectedName = name),
              ),
            ),
            const SizedBox(height: 12),
            FilledButton.icon(
              onPressed: () {
                Navigator.of(context).pop(
                  (point: _selected, name: _selectedName),
                );
              },
              style: FilledButton.styleFrom(
                minimumSize: const Size(double.infinity, 52),
                backgroundColor: CampusColors.amethyst,
              ),
              icon: const Icon(Icons.check_circle_rounded),
              label: Text(
                'Confirm Bus Stop Pin (${_selected.latitude.toStringAsFixed(5)}, ${_selected.longitude.toStringAsFixed(5)})',
                style: const TextStyle(fontWeight: FontWeight.w800),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
