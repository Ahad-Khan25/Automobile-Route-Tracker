import 'dart:async';
import 'package:campus_navigator/core/config.dart';
import 'package:campus_navigator/core/constants.dart';
import 'package:campus_navigator/core/geo_utils.dart';
import 'package:campus_navigator/core/location_parser.dart';
import 'package:campus_navigator/state/controllers.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:latlong2/latlong.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  // ==========================================================================
  // 1. Table-Driven LocationParser Suite (45+ test cases)
  // ==========================================================================
  group('LocationParser — Table-Driven Suite (45+ cases)', () {
    late http.Client mockHttpClient;
    late LocationParser parser;

    setUp(() {
      mockHttpClient = MockClient((http.Request req) async {
        final url = req.url.toString();

        if (url == 'https://maps.app.goo.gl/abc123') {
          return http.Response(
            '',
            302,
            headers: <String, String>{
              'location':
                  'https://www.google.com/maps/place/Class+9/@33.6845,73.0480,17z/data=!8m2!3d33.6848!4d73.0482',
            },
          );
        }

        if (url == 'https://goo.gl/maps/short2hop') {
          return http.Response(
            '',
            301,
            headers: <String, String>{
              'location': 'https://maps.app.goo.gl/abc123',
            },
          );
        }

        if (url == 'https://maps.app.goo.gl/consent1') {
          return http.Response(
            '',
            302,
            headers: <String, String>{
              'location':
                  'https://consent.google.com/m?continue=https%3A%2F%2Fwww.google.com%2Fmaps%2F%3Fq%3D33.6850%2C73.0490',
            },
          );
        }

        if (url == 'https://maps.app.goo.gl/consent_bad') {
          return http.Response(
            '',
            302,
            headers: <String, String>{
              'location': 'https://consent.google.com/m',
            },
          );
        }

        if (url == 'https://maps.app.goo.gl/loopA') {
          return http.Response(
            '',
            302,
            headers: <String, String>{
              'location': 'https://maps.app.goo.gl/loopB',
            },
          );
        }

        if (url == 'https://maps.app.goo.gl/loopB') {
          return http.Response(
            '',
            302,
            headers: <String, String>{
              'location': 'https://maps.app.goo.gl/loopA',
            },
          );
        }

        if (url.startsWith('https://maps.app.goo.gl/hop')) {
          final hopNum =
              int.tryParse(url.replaceFirst('https://maps.app.goo.gl/hop', '')) ??
                  1;
          return http.Response(
            '',
            302,
            headers: <String, String>{
              'location': 'https://maps.app.goo.gl/hop${hopNum + 1}',
            },
          );
        }

        if (url == 'https://maps.app.goo.gl/evil') {
          return http.Response(
            '',
            302,
            headers: <String, String>{
              'location': 'https://evil-phishing.example.com/maps?q=33.6,73.0',
            },
          );
        }

        if (url == 'https://maps.app.goo.gl/http_downgrade') {
          return http.Response(
            '',
            302,
            headers: <String, String>{
              'location': 'http://www.google.com/maps?q=33.6844,73.0479',
            },
          );
        }

        if (url == 'https://maps.app.goo.gl/timeout') {
          await Future<void>.delayed(const Duration(milliseconds: 500));
          return http.Response('', 200);
        }

        return http.Response('Not found', 404);
      });

      parser = LocationParser(
        httpClient: mockHttpClient,
        campusCenter: kCampusCenter,
        totalTimeout: const Duration(milliseconds: 250),
      );
    });

    final validCases = <({
      String description,
      String input,
      double expectedLat,
      double expectedLng,
      CaptureSource expectedSource,
      String? expectedSuggestedName,
      String? expectedWarningSubstring,
    })>[
      (
        description:
            '1. Google Maps place URL with both @center and !3d!4d pin (!3d!4d wins)',
        input:
            'https://www.google.com/maps/place/Admin+Block/@33.7715,72.7511,17z/data=!3m1!4b1!4m6!3m5!1s0x0:0x0!8m2!3d33.7720!4d72.7515',
        expectedLat: 33.7720,
        expectedLng: 72.7515,
        expectedSource: CaptureSource.mapsLink,
        expectedSuggestedName: 'Admin Block',
        expectedWarningSubstring: 'from campus',
      ),
      (
        description: '2. Google Maps ?q=lat,lng URL',
        input: 'https://www.google.com/maps?q=33.7715,72.7511',
        expectedLat: 33.7715,
        expectedLng: 72.7511,
        expectedSource: CaptureSource.mapsLink,
        expectedSuggestedName: null,
        expectedWarningSubstring: null,
      ),
      (
        description: '3. Google Maps ?query=lat,lng URL (search api=1)',
        input:
            'https://www.google.com/maps/search/?api=1&query=33.6845,73.0481',
        expectedLat: 33.6845,
        expectedLng: 73.0481,
        expectedSource: CaptureSource.mapsLink,
        expectedSuggestedName: null,
        expectedWarningSubstring: null,
      ),
      (
        description: '4. Google Maps @lat,lng,18z center-only link adds warning',
        input: 'https://www.google.com/maps/@33.7715,72.7511,18z',
        expectedLat: 33.7715,
        expectedLng: 72.7511,
        expectedSource: CaptureSource.mapsLink,
        expectedSuggestedName: null,
        expectedWarningSubstring: 'Map center used; verify the pin',
      ),
      (
        description: '5. maps.google.com/?ll=lat,lng&z=17',
        input: 'https://maps.google.com/?ll=33.7715,72.7511&z=17',
        expectedLat: 33.7715,
        expectedLng: 72.7511,
        expectedSource: CaptureSource.mapsLink,
        expectedSuggestedName: null,
        expectedWarningSubstring: null,
      ),
      (
        description: '6. Google Maps ?destination=lat,lng',
        input:
            'https://www.google.com/maps/dir/?api=1&destination=33.6851,73.0485',
        expectedLat: 33.6851,
        expectedLng: 73.0485,
        expectedSource: CaptureSource.mapsLink,
        expectedSuggestedName: null,
        expectedWarningSubstring: null,
      ),
      (
        description: '7. Google Maps ?center=lat,lng adds center warning',
        input: 'https://www.google.com/maps?center=33.6844,73.0479&zoom=16',
        expectedLat: 33.6844,
        expectedLng: 73.0479,
        expectedSource: CaptureSource.mapsLink,
        expectedSuggestedName: null,
        expectedWarningSubstring: 'Map center used; verify the pin',
      ),
      (
        description: '8. Apple Maps ?ll=lat,lng',
        input: 'https://maps.apple.com/?ll=33.7715,72.7511&q=Physics+Lab',
        expectedLat: 33.7715,
        expectedLng: 72.7511,
        expectedSource: CaptureSource.mapsLink,
        expectedSuggestedName: 'Physics Lab',
        expectedWarningSubstring: null,
      ),
      (
        description: '9. OpenStreetMap #map=19/lat/lng',
        input: 'https://www.openstreetmap.org/#map=19/33.7715/72.7511',
        expectedLat: 33.7715,
        expectedLng: 72.7511,
        expectedSource: CaptureSource.mapsLink,
        expectedSuggestedName: null,
        expectedWarningSubstring: null,
      ),
      (
        description: '10. OpenStreetMap ?mlat=&mlon=',
        input:
            'https://www.openstreetmap.org/?mlat=33.7715&mlon=72.7511#map=18/33.7715/72.7511',
        expectedLat: 33.7715,
        expectedLng: 72.7511,
        expectedSource: CaptureSource.mapsLink,
        expectedSuggestedName: null,
        expectedWarningSubstring: null,
      ),
      (
        description: '11. Waze link https://waze.com/ul?ll=lat,lng',
        input: 'https://waze.com/ul?ll=33.7715,72.7511&navigate=yes',
        expectedLat: 33.7715,
        expectedLng: 72.7511,
        expectedSource: CaptureSource.mapsLink,
        expectedSuggestedName: null,
        expectedWarningSubstring: null,
      ),
      (
        description:
            '12. Chat message with embedded short link maps.app.goo.gl',
        input: 'Class 9 is here https://maps.app.goo.gl/abc123 thanks',
        expectedLat: 33.6848,
        expectedLng: 73.0482,
        expectedSource: CaptureSource.mapsLink,
        expectedSuggestedName: 'Class 9',
        expectedWarningSubstring: null,
      ),
      (
        description: '13. Multi-hop short link goo.gl/maps -> maps.app.goo.gl',
        input: 'Admin block: https://goo.gl/maps/short2hop.',
        expectedLat: 33.6848,
        expectedLng: 73.0482,
        expectedSource: CaptureSource.mapsLink,
        expectedSuggestedName: 'Class 9',
        expectedWarningSubstring: null,
      ),
      (
        description: '14. Short link through consent.google.com continue= param',
        input: 'https://maps.app.goo.gl/consent1',
        expectedLat: 33.6850,
        expectedLng: 73.0490,
        expectedSource: CaptureSource.mapsLink,
        expectedSuggestedName: null,
        expectedWarningSubstring: null,
      ),
      (
        description: '15. Google Maps /maps/dir/ link with multiple points',
        input:
            'https://www.google.com/maps/dir/33.6840,73.0470/33.6855,73.0492/@33.6847,73.0481,17z',
        expectedLat: 33.6855,
        expectedLng: 73.0492,
        expectedSource: CaptureSource.mapsLink,
        expectedSuggestedName: null,
        expectedWarningSubstring: 'multiple points',
      ),
      (
        description: '16. Standard comma-separated decimal coordinates',
        input: '33.7715, 72.7511',
        expectedLat: 33.7715,
        expectedLng: 72.7511,
        expectedSource: CaptureSource.coordinates,
        expectedSuggestedName: null,
        expectedWarningSubstring: null,
      ),
      (
        description: '17. Space-separated decimal coordinates in parentheses',
        input: '(33.7715 72.7511)',
        expectedLat: 33.7715,
        expectedLng: 72.7511,
        expectedSource: CaptureSource.coordinates,
        expectedSuggestedName: null,
        expectedWarningSubstring: null,
      ),
      (
        description: '18. Semicolon-separated coordinates',
        input: '33.6844; 73.0479',
        expectedLat: 33.6844,
        expectedLng: 73.0479,
        expectedSource: CaptureSource.coordinates,
        expectedSuggestedName: null,
        expectedWarningSubstring: null,
      ),
      (
        description: '19. Newline-separated coordinates',
        input: '33.6844\n73.0479',
        expectedLat: 33.6844,
        expectedLng: 73.0479,
        expectedSource: CaptureSource.coordinates,
        expectedSuggestedName: null,
        expectedWarningSubstring: null,
      ),
      (
        description: '20. Coordinates with N/E suffix letters',
        input: '33.7715N 72.7511E',
        expectedLat: 33.7715,
        expectedLng: 72.7511,
        expectedSource: CaptureSource.coordinates,
        expectedSuggestedName: null,
        expectedWarningSubstring: null,
      ),
      (
        description: '21. Coordinates with N/E and degree symbol',
        input: '33.6844° N, 73.0479° E',
        expectedLat: 33.6844,
        expectedLng: 73.0479,
        expectedSource: CaptureSource.coordinates,
        expectedSuggestedName: null,
        expectedWarningSubstring: null,
      ),
      (
        description: '22. Southern/Western hemisphere S/W letters',
        input: '33.8688 S, 151.2093 W',
        expectedLat: -33.8688,
        expectedLng: -151.2093,
        expectedSource: CaptureSource.coordinates,
        expectedSuggestedName: null,
        expectedWarningSubstring: 'from campus',
      ),
      (
        description: '23. Prefix hemisphere letters N33.6844 E73.0479',
        input: 'N33.6844, E73.0479',
        expectedLat: 33.6844,
        expectedLng: 73.0479,
        expectedSource: CaptureSource.coordinates,
        expectedSuggestedName: null,
        expectedWarningSubstring: null,
      ),
      (
        description:
            '24. Explicit reversed E/N hemisphere letters auto-swap with warning',
        input: '72.7511E, 33.7715N',
        expectedLat: 33.7715,
        expectedLng: 72.7511,
        expectedSource: CaptureSource.coordinates,
        expectedSuggestedName: null,
        expectedWarningSubstring: 'Latitude/longitude may be swapped',
      ),
      (
        description: '25. DMS coordinates with ASCII quotes',
        input: '33°46\'17.4"N 72°45\'04.0"E',
        expectedLat: 33.7715,
        expectedLng: 72.7511,
        expectedSource: CaptureSource.coordinates,
        expectedSuggestedName: null,
        expectedWarningSubstring: null,
      ),
      (
        description: '26. DMS coordinates with Unicode prime ′ and ″ and º',
        input: '33º46′17.4″N, 72º45′04.0″E',
        expectedLat: 33.7715,
        expectedLng: 72.7511,
        expectedSource: CaptureSource.coordinates,
        expectedSuggestedName: null,
        expectedWarningSubstring: null,
      ),
      (
        description: '27. DM (degrees + decimal minutes) coordinates',
        input: "33°46.29'N 72°45.0667'E",
        expectedLat: 33.7715,
        expectedLng: 72.7511,
        expectedSource: CaptureSource.coordinates,
        expectedSuggestedName: null,
        expectedWarningSubstring: null,
      ),
      (
        description: '28. geo:lat,lng URI',
        input: 'geo:33.7715,72.7511',
        expectedLat: 33.7715,
        expectedLng: 72.7511,
        expectedSource: CaptureSource.coordinates,
        expectedSuggestedName: null,
        expectedWarningSubstring: null,
      ),
      (
        description: '29. geo: URI with ?q=lat,lng(Label)',
        input: 'geo:0,0?q=33.6844,73.0479(Main+Auditorium)',
        expectedLat: 33.6844,
        expectedLng: 73.0479,
        expectedSource: CaptureSource.coordinates,
        expectedSuggestedName: 'Main Auditorium',
        expectedWarningSubstring: null,
      ),
      (
        description:
            '30. Swapped lat/lng near campus ("72.7511, 33.7715") -> auto-fixed + warning',
        input: '72.7511, 33.7715',
        expectedLat: 33.7715,
        expectedLng: 72.7511,
        expectedSource: CaptureSource.coordinates,
        expectedSuggestedName: null,
        expectedWarningSubstring: 'Latitude/longitude may be swapped',
      ),
      (
        description:
            '31. Swapped lat/lng with first > 90 ("120.5, 33.7") -> auto-fixed + warning',
        input: '120.5, 33.7',
        expectedLat: 33.7,
        expectedLng: 120.5,
        expectedSource: CaptureSource.coordinates,
        expectedSuggestedName: null,
        expectedWarningSubstring: 'Latitude/longitude may be swapped',
      ),
      (
        description: '32. Full Plus Code (Open Location Code) 8J5MM2MX+X5',
        input: '8J5MM2MX+X5',
        expectedLat: 33.6849,
        expectedLng: 73.0479,
        expectedSource: CaptureSource.plusCode,
        expectedSuggestedName: null,
        expectedWarningSubstring: null,
      ),
      (
        description:
            '33. Short Plus Code M2MX+X5 recovered relative to kCampusCenter',
        input: 'M2MX+X5 Islamabad',
        expectedLat: 33.6849,
        expectedLng: 73.0479,
        expectedSource: CaptureSource.plusCode,
        expectedSuggestedName: null,
        expectedWarningSubstring: 'Short Plus Code',
      ),
      (
        description:
            '34. Full Plus Code 8J2VXMV6+4G (from spec) decodes accurately',
        input: '8J2VXMV6+4G',
        expectedLat: 30.9928,
        expectedLng: 77.6613,
        expectedSource: CaptureSource.plusCode,
        expectedSuggestedName: null,
        expectedWarningSubstring: 'from campus',
      ),
    ];

    for (final tc in validCases) {
      test(tc.description, () async {
        final res = await parser.parseInput(tc.input);
        expect(res.isSuccess, isTrue, reason: 'Error was: ${res.error}');
        expect(res.point, isNotNull);
        expect(res.point!.lat, closeTo(tc.expectedLat, 0.002));
        expect(res.point!.lng, closeTo(tc.expectedLng, 0.002));
        expect(res.point!.source, equals(tc.expectedSource));
        if (tc.expectedSuggestedName != null) {
          expect(res.point!.suggestedName, equals(tc.expectedSuggestedName));
        }
        if (tc.expectedWarningSubstring != null) {
          expect(
            res.point!.warnings
                .any((w) => w.contains(tc.expectedWarningSubstring!)),
            isTrue,
            reason:
                'Expected warning containing "${tc.expectedWarningSubstring}" in ${res.point!.warnings}',
          );
        }
      });
    }

    final invalidOrErrorCases = <({
      String description,
      String input,
      String expectedErrorSubstring,
    })>[
      (
        description: '35. Out-of-range coordinate "999, 10" rejected',
        input: '999, 10',
        expectedErrorSubstring: 'out of range',
      ),
      (
        description: '36. Out-of-range coordinate "10, 999" rejected',
        input: '10, 999',
        expectedErrorSubstring: 'out of range',
      ),
      (
        description: '37. Random non-coordinate text "abc" rejected',
        input: 'abc',
        expectedErrorSubstring: 'Could not parse',
      ),
      (
        description: '38. Empty string rejected',
        input: '   ',
        expectedErrorSubstring: 'Please enter or paste',
      ),
      (
        description: '39. Extremely long garbage text (>4096 chars) rejected',
        input: 'x' * 5000,
        expectedErrorSubstring: 'too long',
      ),
      (
        description:
            '40. Place-name-only Maps link (?cid=123) returns exact no-coordinates error',
        input: 'https://maps.google.com/?cid=1234567890',
        expectedErrorSubstring:
            'This link only has a place name, not coordinates.',
      ),
      (
        description:
            '41. /place/Admin+Block without @ or !3d returns exact no-coordinates error',
        input: 'https://www.google.com/maps/place/Admin+Block',
        expectedErrorSubstring:
            'This link only has a place name, not coordinates.',
      ),
      (
        description: '42. Short link redirect loop rejected',
        input: 'https://maps.app.goo.gl/loopA',
        expectedErrorSubstring: 'Redirect loop',
      ),
      (
        description: '43. Short link >5 hops rejected',
        input: 'https://maps.app.goo.gl/hop1',
        expectedErrorSubstring: 'maximum redirect limit',
      ),
      (
        description: '44. Short link redirecting to non-allowlisted host rejected',
        input: 'https://maps.app.goo.gl/evil',
        expectedErrorSubstring: 'untrusted domain',
      ),
      (
        description: '45. Short link redirecting to insecure HTTP rejected',
        input: 'https://maps.app.goo.gl/http_downgrade',
        expectedErrorSubstring: 'non-HTTPS',
      ),
      (
        description: '46. Short link timeout handled cleanly',
        input: 'https://maps.app.goo.gl/timeout',
        expectedErrorSubstring: 'timed out',
      ),
      (
        description: '47. Broken consent.google.com link without continue=',
        input: 'https://maps.app.goo.gl/consent_bad',
        expectedErrorSubstring: 'consent',
      ),
      (
        description: '48. g.co/kgs knowledge link rejected clearly',
        input: 'https://g.co/kgs/abc123',
        expectedErrorSubstring: 'g.co/kgs',
      ),
    ];

    for (final tc in invalidOrErrorCases) {
      test(tc.description, () async {
        final res = await parser.parseInput(tc.input);
        expect(res.isSuccess, isFalse);
        expect(res.error, isNotNull);
        expect(
          res.error!.toLowerCase(),
          contains(tc.expectedErrorSubstring.toLowerCase()),
        );
      });
    }
  });

  // ==========================================================================
  // 2. averageFixes Unit Tests
  // ==========================================================================
  group('averageFixes — Outlier Rejection, Weighting, Stale & Mocked', () {
    test('Returns null when fewer than 3 fixes are provided', () {
      final now = DateTime.now();
      final res = averageFixes(<Fix>[
        Fix(lat: 33.6844, lng: 73.0479, accuracyM: 5.0, timestamp: now),
        Fix(lat: 33.6845, lng: 73.0479, accuracyM: 6.0, timestamp: now),
      ]);
      expect(res, isNull);
    });

    test('Drops stale fixes older than kMaxFixAge', () {
      final now = DateTime.now();
      final res = averageFixes(
        <Fix>[
          Fix(
            lat: 33.6900,
            lng: 73.0500,
            accuracyM: 4.0,
            timestamp: now.subtract(const Duration(seconds: 25)),
          ),
          Fix(lat: 33.6844, lng: 73.0479, accuracyM: 6.0, timestamp: now),
          Fix(lat: 33.68441, lng: 73.04791, accuracyM: 6.0, timestamp: now),
          Fix(lat: 33.68439, lng: 73.04789, accuracyM: 6.0, timestamp: now),
        ],
        now: now,
      );
      expect(res, isNotNull);
      expect(res!.usedSamples, equals(3));
      expect(res.lat, closeTo(33.6844, 0.0001));
    });

    test('Drops fixes with accuracy worse than 2x the best fix and spatial outliers', () {
      final now = DateTime.now();
      final res = averageFixes(
        <Fix>[
          Fix(lat: 33.68440, lng: 73.04790, accuracyM: 5.0, timestamp: now),
          Fix(lat: 33.68441, lng: 73.04791, accuracyM: 6.0, timestamp: now),
          Fix(lat: 33.68439, lng: 73.04789, accuracyM: 5.5, timestamp: now),
          Fix(lat: 33.68442, lng: 73.04790, accuracyM: 7.0, timestamp: now),
          // Accuracy > 2x best (15.0 > 10.0) -> dropped
          Fix(lat: 33.68900, lng: 73.05500, accuracyM: 15.0, timestamp: now),
          // Spatial outlier with good accuracy but 500 m away -> dropped by 2.5 MAD
          Fix(lat: 33.68900, lng: 73.05200, accuracyM: 6.0, timestamp: now),
        ],
        now: now,
      );
      expect(res, isNotNull);
      expect(res!.usedSamples, equals(4));
      expect(res.lat, closeTo(33.68440, 0.00005));
      expect(res.lng, closeTo(73.04790, 0.00005));
      expect(res.accuracyM, lessThanOrEqualTo(5.0));
    });

    test('Weights high-accuracy fixes more heavily (1/accuracy^2) and flags mocked', () {
      final now = DateTime.now();
      final res = averageFixes(
        <Fix>[
          Fix(
            lat: 33.68440,
            lng: 73.04790,
            accuracyM: 4.0,
            timestamp: now,
            isMocked: true,
          ),
          Fix(lat: 33.68440, lng: 73.04790, accuracyM: 4.0, timestamp: now),
          Fix(lat: 33.68446, lng: 73.04796, accuracyM: 8.0, timestamp: now),
        ],
        now: now,
      );
      expect(res, isNotNull);
      expect(res!.isMocked, isTrue);
      // Since 4.0m has 4x the weight of 8.0m, result must be much closer to 33.68440 than 33.68446
      expect((res.lat - 33.68440).abs(), lessThan(0.000015));
    });
  });

  // ==========================================================================
  // 3. LocationCaptureController Tests
  // ==========================================================================
  group('LocationCaptureController — Permissions, Capture, Idempotency & Outbox', () {
    test('Handles permission states (servicesOff, denied, deniedForever)', () async {
      final locCtrl = LocationsController();
      LocPermission simulatedPerm = LocPermission.servicesOff;

      final capCtrl = LocationCaptureController(
        locationsController: locCtrl,
        permissionCheckerOverride: () async => simulatedPerm,
      );

      await capCtrl.startLive();
      expect(capCtrl.status, equals(CaptureStatus.servicesOff));

      simulatedPerm = LocPermission.denied;
      await capCtrl.startLive();
      expect(capCtrl.status, equals(CaptureStatus.needsPermission));

      simulatedPerm = LocPermission.deniedForever;
      await capCtrl.startLive();
      expect(capCtrl.status, equals(CaptureStatus.needsPermission));
      expect(capCtrl.error, contains('permanently denied'));
    });

    test('captureAveraged collects stream fixes and produces verifiedOnSite point', () async {
      final locCtrl = LocationsController();
      final now = DateTime.now();

      final capCtrl = LocationCaptureController(
        locationsController: locCtrl,
        captureWindowOverride: const Duration(milliseconds: 250),
        permissionCheckerOverride: () async => LocPermission.granted,
        positionStreamOverride: () => Stream<Fix>.fromIterable(<Fix>[
          Fix(lat: 33.68440, lng: 73.04790, accuracyM: 6.0, timestamp: now),
          Fix(lat: 33.68441, lng: 73.04791, accuracyM: 5.0, timestamp: now),
          Fix(lat: 33.68439, lng: 73.04789, accuracyM: 5.5, timestamp: now),
          Fix(lat: 33.68440, lng: 73.04790, accuracyM: 4.5, timestamp: now),
        ]),
      );

      await capCtrl.captureAveraged();
      expect(capCtrl.status, equals(CaptureStatus.ready));
      expect(capCtrl.point, isNotNull);
      expect(capCtrl.point!.verifiedOnSite, isTrue);
      expect(capCtrl.point!.source, equals(CaptureSource.gps));
      expect(capCtrl.point!.accuracyM, lessThanOrEqualTo(kGoodAccuracyM));
    });

    test('Sanity checks: nearbyExisting, distanceFromCampusM, and idempotent saveAsNew', () async {
      final locCtrl = LocationsController();
      final secCtrl = SectionsController();
      final upsertedPayloads = <String, Map<String, dynamic>>{};

      final capCtrl = LocationCaptureController(
        locationsController: locCtrl,
        sectionsController: secCtrl,
        remoteUpsertOverride: (payload) async {
          upsertedPayloads[payload['id'].toString()] = payload;
          return true;
        },
      );

      // Pin right next to seeded Lecture Hall A-101 (33.6844 + 0.0008, 73.0479 + 0.0006)
      capCtrl.setMapPin(
        LatLng(kCampusCenter.latitude + 0.0008, kCampusCenter.longitude + 0.0006),
      );
      final nearby = capCtrl.nearbyExisting(radiusM: kDuplicateRadiusM);
      expect(nearby.isNotEmpty, isTrue);
      expect(nearby.first.name, contains('A-101'));

      // Duplicate name in same section is blocked
      final dupErr = await capCtrl.saveAsNew(
        name: 'Lecture Hall A-101 (Main Auditorium)',
        sectionId: 'sec-lecture-rooms',
      );
      expect(dupErr, isNotNull);
      expect(dupErr, contains('already exists'));

      // Save with a new name twice in the same session -> idempotent (same UUID, 1 row!)
      final err1 = await capCtrl.saveAsNew(
        name: 'Physics Research Annex',
        sectionId: 'sec-labs',
        building: 'Science Block',
        floor: 'Ground Floor',
        roomNumber: 'PHY-01',
      );
      expect(err1, isNull);

      final err2 = await capCtrl.saveAsNew(
        name: 'Physics Research Annex',
        sectionId: 'sec-labs',
        building: 'Science Block',
        floor: 'Ground Floor',
        roomNumber: 'PHY-01',
      );
      expect(err2, isNull);
      expect(upsertedPayloads.length, equals(1));
    });

    test('Offline outbox queues failed network saves and syncs on reconnect', () async {
      final locCtrl = LocationsController();
      final secCtrl = SectionsController();
      bool networkOnline = false;
      final syncedIds = <String>[];

      final capCtrl = LocationCaptureController(
        locationsController: locCtrl,
        sectionsController: secCtrl,
        remoteUpsertOverride: (payload) async {
          if (!networkOnline) {
            throw Exception('SocketException: No internet');
          }
          syncedIds.add(payload['id'].toString());
          return true;
        },
      );

      capCtrl.setMapPin(const LatLng(33.6849, 73.0482));
      final offlineMsg = await capCtrl.saveAsNew(
        name: 'Outdoor Sports Pavilion',
        sectionId: 'sec-facilities',
      );
      expect(offlineMsg, contains('Pending Sync'));
      expect(capCtrl.pending.length, equals(1));

      // Now reconnect and retry
      networkOnline = true;
      await capCtrl.syncPendingOutbox();
      expect(capCtrl.pending, isEmpty);
      expect(syncedIds.length, equals(1));
    });
  });

  // ==========================================================================
  // 4. AuthController Email Validation & Optional Google Geocoding API Tests
  // ==========================================================================
  group('AuthController.validateEmail & Google Geocoding Fallback', () {
    test('Accepts valid student, faculty, and standard emails', () {
      expect(AuthController.isValidEmail('student@nu.edu.pk'), isTrue);
      expect(AuthController.isValidEmail('ahad.khan25@gmail.com'), isTrue);
      expect(AuthController.isValidEmail('admin+fast@comsats.edu.pk'), isTrue);
      expect(AuthController.isValidEmail('  faculty_01@nust.edu.pk  '), isTrue);
    });

    test('Rejects invalid emails with specific error messages', () {
      expect(AuthController.isValidEmail(''), isFalse);
      expect(AuthController.isValidEmail('plainaddress'), isFalse);
      expect(AuthController.isValidEmail('@missingusername.com'), isFalse);
      expect(AuthController.isValidEmail('username@.com'), isFalse);
      expect(AuthController.isValidEmail('username@domain'), isFalse);
      expect(AuthController.isValidEmail('username@domain.c'), isFalse);
      expect(AuthController.isValidEmail('username@domain..com'), isFalse);
      expect(AuthController.isValidEmail('.username@domain.com'), isFalse);
      expect(AuthController.isValidEmail('username.@domain.com'), isFalse);
      expect(AuthController.isValidEmail('user..name@domain.com'), isFalse);
      expect(AuthController.isValidEmail('user name@domain.com'), isFalse);
      expect(AuthController.isValidEmail('user@@domain.com'), isFalse);
      expect(AuthController.isValidEmail('user@-domain.com'), isFalse);
    });

    test('Geocodes place-name-only link when Google Maps API key is provided', () async {
      final geocodingClient = MockClient((http.Request req) async {
        if (req.url.host == 'maps.googleapis.com' &&
            req.url.path == '/maps/api/geocode/json') {
          return http.Response(
            '{"status":"OK","results":[{"geometry":{"location":{"lat":33.6852,"lng":73.0484}}}]}',
            200,
          );
        }
        return http.Response('Not found', 404);
      });

      final parserWithKey = LocationParser(
        httpClient: geocodingClient,
        googleMapsApiKey: 'test-google-api-key',
      );

      final res = await parserWithKey.parseInput(
        'https://www.google.com/maps/place/Admin+Block',
      );
      expect(res.isSuccess, isTrue);
      expect(res.point!.lat, closeTo(33.6852, 0.0001));
      expect(res.point!.lng, closeTo(73.0484, 0.0001));
      expect(res.point!.suggestedName, equals('Admin Block'));
    });
  });
}
