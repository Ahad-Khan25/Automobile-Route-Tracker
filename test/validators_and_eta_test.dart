import 'package:flutter_test/flutter_test.dart';
import 'package:unibus/core/eta/eta_engine.dart';
import 'package:unibus/core/geo_utils.dart';
import 'package:unibus/core/validators.dart';

void main() {
  group('UniBusValidators — E.164 Phone Normalizer', () {
    test('normalizes Pakistan 03XX, 3XX, +923XX, 00923XX, and formatted inputs', () {
      expect(
        UniBusValidators.normalizePhoneToE164('03001234567'),
        equals('+923001234567'),
      );
      expect(
        UniBusValidators.normalizePhoneToE164('3001234567'),
        equals('+923001234567'),
      );
      expect(
        UniBusValidators.normalizePhoneToE164('+923001234567'),
        equals('+923001234567'),
      );
      expect(
        UniBusValidators.normalizePhoneToE164('00923001234567'),
        equals('+923001234567'),
      );
      expect(
        UniBusValidators.normalizePhoneToE164('0300-123 4567'),
        equals('+923001234567'),
      );
      expect(
        UniBusValidators.normalizePhoneToE164('+92 0321 9876543'),
        equals('+923219876543'),
      );
    });

    test('rejects invalid phone numbers and disallowed country codes', () {
      expect(
        () => UniBusValidators.normalizePhoneToE164(''),
        throwsFormatException,
      );
      expect(
        () => UniBusValidators.normalizePhoneToE164('0300123'),
        throwsFormatException,
      );
      expect(
        () => UniBusValidators.normalizePhoneToE164('+33123456789'),
        throwsFormatException,
      );
    });
  });

  group('UniBusValidators — Bus Number, Number Plate & Driver Login ID', () {
    test('normalizes bus numbers (letters, digits, or mix 1..10 uppercase)', () {
      expect(UniBusValidators.normalizeBusNumber('12'), equals('12'));
      expect(UniBusValidators.normalizeBusNumber('7b'), equals('7B'));
      expect(UniBusValidators.normalizeBusNumber('bus12'), equals('BUS12'));
      expect(UniBusValidators.normalizeBusNumber('a'), equals('A'));
      expect(
        () => UniBusValidators.normalizeBusNumber('BUS-12-TOO-LONG'),
        throwsFormatException,
      );
      expect(
        () => UniBusValidators.normalizeBusNumber(''),
        throwsFormatException,
      );
    });

    test('normalizes vehicle number plates', () {
      expect(
        UniBusValidators.normalizeNumberPlate('ict-4821'),
        equals('ICT-4821'),
      );
      expect(
        UniBusValidators.normalizeNumberPlate('  rik   9034 '),
        equals('RIK 9034'),
      );
      expect(
        () => UniBusValidators.normalizeNumberPlate('A'),
        throwsFormatException,
      );
    });

    test('validates driver login ID and synthetic non-routable email', () {
      expect(
        UniBusValidators.normalizeDriverLoginId('Tariq.Bus12'),
        equals('tariq.bus12'),
      );
      expect(
        UniBusValidators.driverSyntheticEmail('Tariq.Bus12'),
        equals('tariq.bus12@drivers.unibus.invalid'),
      );
      expect(
        () => UniBusValidators.normalizeDriverLoginId('ab'),
        throwsFormatException,
      );
    });
  });

  group('UniBusEtaEngine — Stop ETAs, Inbound Reversal, Dwell & Catch-Up Helper', () {
    final testStops = <EtaStopInput>[
      const EtaStopInput(
        id: 's1',
        name: 'Saddar GPO Stop',
        point: GeoPoint(33.5973, 73.0479),
        seq: 1,
        offsetMin: 0,
        inboundOffsetMin: 40,
        dwellSec: 60,
        isTerminal: true,
      ),
      const EtaStopInput(
        id: 's2',
        name: 'Tarnol Phatak Stop',
        point: GeoPoint(33.6520, 72.9106),
        seq: 2,
        offsetMin: 18,
        inboundOffsetMin: 22,
        dwellSec: 60,
      ),
      const EtaStopInput(
        id: 's3',
        name: 'Taxila Underpass Chowk',
        point: GeoPoint(33.7463, 72.7859),
        seq: 3,
        offsetMin: 32,
        inboundOffsetMin: 8,
        dwellSec: 45,
      ),
      const EtaStopInput(
        id: 's4',
        name: 'COMSATS Wah Campus Main Gate',
        point: GeoPoint(33.7836, 72.7231),
        seq: 4,
        offsetMin: 40,
        inboundOffsetMin: 0,
        dwellSec: 60,
        isTerminal: true,
      ),
    ];

    test('reverses stop order for inbound afternoon drop trips', () {
      final outbound =
          UniBusEtaEngine.orderStopsForDirection(testStops, 'outbound');
      final inbound =
          UniBusEtaEngine.orderStopsForDirection(testStops, 'inbound');

      expect(outbound.first.id, equals('s1'));
      expect(outbound.last.id, equals('s4'));
      expect(inbound.first.id, equals('s4'));
      expect(inbound.last.id, equals('s1'));
    });

    test('computes monotonically increasing live ETAs with intermediate dwell accumulation', () {
      final now = DateTime(2026, 11, 29, 7, 30);
      final snapshot = UniBusEtaEngine.computeTripEtas(
        stops: testStops,
        direction: 'outbound',
        currentBusPosition: const GeoPoint(33.6200, 72.9900),
        rawSpeedMps: 10.0,
        lastPingTimestamp: now.subtract(const Duration(seconds: 5)),
        now: now,
        isTripActive: true,
        arrivedStopIds: const <String>{'s1'},
      );

      expect(snapshot.liveState, equals(BusLiveState.onTime));
      expect(snapshot.stopEtas.first.isPassed, isTrue);
      expect(snapshot.stopEtas[1].isNextStop, isTrue);
      expect(
        snapshot.stopEtas[2].etaSeconds,
        greaterThan(snapshot.stopEtas[1].etaSeconds + 45),
      );
      expect(
        snapshot.stopEtas[3].etaSeconds,
        greaterThan(snapshot.stopEtas[2].etaSeconds),
      );
    });

    test('flags stale (>90s) and signal lost (>300s) GPS pings', () {
      final now = DateTime(2026, 11, 29, 8, 0);
      final staleSnap = UniBusEtaEngine.computeTripEtas(
        stops: testStops,
        direction: 'outbound',
        currentBusPosition: const GeoPoint(33.6520, 72.9106),
        rawSpeedMps: 9.0,
        lastPingTimestamp: now.subtract(const Duration(seconds: 120)),
        now: now,
        isTripActive: true,
      );
      expect(staleSnap.isStale, isTrue);
      expect(staleSnap.isSignalLost, isFalse);

      final lostSnap = UniBusEtaEngine.computeTripEtas(
        stops: testStops,
        direction: 'outbound',
        currentBusPosition: const GeoPoint(33.6520, 72.9106),
        rawSpeedMps: 9.0,
        lastPingTimestamp: now.subtract(const Duration(seconds: 340)),
        now: now,
        isTripActive: true,
      );
      expect(lostSnap.isSignalLost, isTrue);
      expect(lostSnap.liveState, equals(BusLiveState.signalLost));
    });

    test('computes Missed the Bus Catch-Up verdicts for Walk vs Ride', () {
      final now = DateTime(2026, 11, 29, 7, 30);
      final snapshot = UniBusEtaEngine.computeTripEtas(
        stops: testStops,
        direction: 'outbound',
        currentBusPosition: const GeoPoint(33.6100, 73.0100),
        rawSpeedMps: 9.5,
        lastPingTimestamp: now,
        now: now,
        isTripActive: true,
        arrivedStopIds: const <String>{'s1'},
      );

      // Student standing near Tarnol Phatak Stop (s2)
      const studentLoc = GeoPoint(33.6505, 72.9120);
      final walkOptions = UniBusEtaEngine.computeCatchUpOptions(
        studentLocation: studentLoc,
        stopEtas: snapshot.stopEtas,
        mode: CatchUpTravelMode.walk,
      );
      final rideOptions = UniBusEtaEngine.computeCatchUpOptions(
        studentLocation: studentLoc,
        stopEtas: snapshot.stopEtas,
        mode: CatchUpTravelMode.ride,
      );

      expect(walkOptions, isNotEmpty);
      expect(walkOptions.first.verdict, equals(CatchUpVerdict.canMakeIt));
      expect(walkOptions.first.isRecommended, isTrue);
      expect(
        rideOptions.first.studentTravelSeconds,
        lessThan(walkOptions.first.studentTravelSeconds),
      );
    });
  });
}
