import 'package:campus_navigator/core/geo_utils.dart';
import 'package:campus_navigator/data/fake_seed.dart';
import 'package:campus_navigator/data/models.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';

void main() {
  group('Phase 0 Contract & GeoUtils Smoke Tests', () {
    test('FakeSeedData has >= 3 sections and >= 2 locations per section', () {
      final sections = FakeSeedData.sections;
      final locations = FakeSeedData.locations;
      expect(sections.length, greaterThanOrEqualTo(5));
      for (final s in sections) {
        final inSec = locations.where((l) => l.sectionId == s.id).toList();
        expect(inSec.length, greaterThanOrEqualTo(2));
      }
    });

    test('GeoUtils haversine, snapToPolyline, and generateSteps work', () {
      const a = LatLng(33.6844, 73.0479);
      const b = LatLng(33.6854, 73.0479);
      final dist = GeoUtils.haversineDistance(a, b);
      expect(dist, inInclusiveRange(105.0, 118.0));

      final route = RouteInfo(
        id: 'r1',
        locationId: 'l1',
        originLabel: 'Main Gate',
        waypoints: const <Waypoint>[
          Waypoint(lat: 33.6844, lng: 73.0479),
          Waypoint(lat: 33.6850, lng: 73.0479),
          Waypoint(
            lat: 33.6850,
            lng: 73.0488,
            instruction: 'Take stairs to 1st floor',
          ),
        ],
        distanceMeters: 150,
      );

      final built = GeoUtils.buildPathAndConnector(
        start: const LatLng(33.6843, 73.0478),
        destination: const LatLng(33.6850, 73.0488),
        route: route,
      );
      expect(built.path.length, greaterThanOrEqualTo(3));

      final steps = GeoUtils.generateSteps(
        path: built.path,
        destinationName: 'Smart Classroom A-204',
        instructionsByVertex: built.instructionsByVertex,
      );
      expect(steps.isNotEmpty, isTrue);
      expect(steps.last.maneuver, equals('arrive'));
    });
  });
}
