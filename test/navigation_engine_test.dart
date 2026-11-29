import 'package:campus_navigator/core/geo_utils.dart';
import 'package:campus_navigator/state/controllers.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  group('GeoUtils — Pure Dart Navigation Engine Unit Tests', () {
    test('Haversine distance and bearing accuracy', () {
      const gate = LatLng(33.6844, 73.0479);
      const north100m = LatLng(33.6853, 73.0479);
      const east100m = LatLng(33.6844, 73.0490);

      final dNorth = GeoUtils.haversineDistance(gate, north100m);
      expect(dNorth, inInclusiveRange(98.0, 102.0));

      final brngNorth = GeoUtils.bearing(gate, north100m);
      expect(brngNorth, closeTo(0.0, 1.0));
      expect(GeoUtils.compassDirection(brngNorth), equals('north'));

      final brngEast = GeoUtils.bearing(gate, east100m);
      expect(brngEast, closeTo(90.0, 1.5));
      expect(GeoUtils.compassDirection(brngEast), equals('east'));
    });

    test('Turn angle thresholds: <20 straight, 20-60 slight, 60-120 left/right, >120 sharp', () {
      expect(GeoUtils.classifyManeuver(0.0), equals('straight'));
      expect(GeoUtils.classifyManeuver(18.5), equals('straight'));
      expect(GeoUtils.classifyManeuver(-19.9), equals('straight'));

      expect(GeoUtils.classifyManeuver(35.0), equals('slight_right'));
      expect(GeoUtils.classifyManeuver(-45.0), equals('slight_left'));

      expect(GeoUtils.classifyManeuver(90.0), equals('right'));
      expect(GeoUtils.classifyManeuver(-85.0), equals('left'));

      expect(GeoUtils.classifyManeuver(145.0), equals('sharp_right'));
      expect(GeoUtils.classifyManeuver(-150.0), equals('sharp_left'));
    });

    test('nearestPointOnSegment and snapToPolyline project accurately', () {
      const a = LatLng(33.6840, 73.0470);
      const b = LatLng(33.6840, 73.0490);
      const c = LatLng(33.6860, 73.0490);
      final poly = <LatLng>[a, b, c];

      // Point slightly south of midpoint of segment a-b
      const query = LatLng(33.6838, 73.0480);
      final snap = GeoUtils.snapToPolyline(query, poly);

      expect(snap.segmentIndex, equals(0));
      expect(snap.segmentFraction, closeTo(0.5, 0.05));
      expect(snap.snappedPoint.latitude, closeTo(33.6840, 0.00005));
      expect(snap.snappedPoint.longitude, closeTo(73.0480, 0.00005));
      expect(snap.distanceFromPolylineMeters, inInclusiveRange(20.0, 25.0));
    });

    test('generateSteps merges tiny segments (<8 m) and honors admin instructions', () {
      const p0 = LatLng(33.68440, 73.04790);
      // p1 is only ~3 meters away (micro-segment < 8 m -> merged)
      const p1 = LatLng(33.68442, 73.04790);
      // p2 is ~70 meters north
      const p2 = LatLng(33.68505, 73.04790);
      // p3 turns 90 degrees east for ~65 meters
      const p3 = LatLng(33.68505, 73.04860);

      final steps = GeoUtils.generateSteps(
        path: const <LatLng>[p0, p1, p2, p3],
        destinationName: 'Smart Classroom A-204',
        instructionsByVertex: const <int, String>{
          2: 'Take the central stairs to the 1st Floor and turn right',
        },
      );

      expect(steps.length, equals(3));
      expect(steps[0].maneuver, equals('start'));
      expect(steps[1].maneuver, equals('right'));
      expect(
        steps[1].text,
        equals('Take the central stairs to the 1st Floor and turn right'),
      );
      expect(steps[2].maneuver, equals('arrive'));
      expect(steps[2].text, contains('Arrive at Smart Classroom A-204'));
    });

    test('NavigationController builds dashed connector and runs simulation', () async {
      final routesCtrl = RoutesController();
      final navCtrl = NavigationController(routesCtrl);
      final dest = const Location(
        id: 'loc-lr-101',
        sectionId: 'sec-lecture-rooms',
        sectionName: 'Lecture Rooms',
        name: 'Lecture Hall A-101',
        lat: 33.6852,
        lng: 73.0485,
        hasRoute: true,
      );

      // Start from an off-route custom point so a dashed connector is built
      await navCtrl.start(
        dest,
        const StartPoint.atPoint(LatLng(33.6838, 73.0472)),
      );

      expect(navCtrl.nav.status, equals(NavStatus.active));
      expect(navCtrl.nav.path.length, greaterThanOrEqualTo(3));
      expect(navCtrl.nav.connector.length, equals(2));
      expect(navCtrl.nav.steps.isNotEmpty, isTrue);
      expect(navCtrl.nav.remainingMeters, greaterThan(50.0));

      navCtrl.setSimulation(true);
      expect(navCtrl.nav.simulated, isTrue);
      navCtrl.stop();
      expect(navCtrl.nav.status, equals(NavStatus.idle));
    });
  });
}
