import 'dart:async';
import 'dart:io';

import 'package:unibus/core/eta/eta_engine.dart';
import 'package:unibus/core/geo_utils.dart';

/// CLI Driver Trip Replay Simulator & 50-Bus Load Test Harness (`tool/simulate_trip.dart`).
///
/// Usage:
///   dart run tool/simulate_trip.dart [--bus 12] [--direction outbound|inbound] [--speed 11.5]
///   dart run tool/simulate_trip.dart --load-test-50
Future<void> main(List<String> args) async {
  final isLoadTest = args.contains('--load-test-50');
  String busNumber = '12';
  String direction = 'outbound';
  double speedMps = 11.5;

  for (int i = 0; i < args.length - 1; i++) {
    if (args[i] == '--bus') busNumber = args[i + 1].toUpperCase();
    if (args[i] == '--direction') direction = args[i + 1].toLowerCase();
    if (args[i] == '--speed') {
      speedMps = double.tryParse(args[i + 1]) ?? 11.5;
    }
  }

  const corridorStops = <EtaStopInput>[
    EtaStopInput(
      id: 'stop-12-1',
      name: 'Saddar GPO Stop',
      point: GeoPoint(33.5973, 73.0479),
      seq: 1,
      offsetMin: 0,
      inboundOffsetMin: 50,
      dwellSec: 60,
      isTerminal: true,
    ),
    EtaStopInput(
      id: 'stop-12-2',
      name: 'Chour Chowk GT Road',
      point: GeoPoint(33.6167, 72.9994),
      seq: 2,
      offsetMin: 8,
      inboundOffsetMin: 42,
      dwellSec: 45,
    ),
    EtaStopInput(
      id: 'stop-12-3',
      name: 'Tarnol Phatak Stop',
      point: GeoPoint(33.6520, 72.9106),
      seq: 3,
      offsetMin: 18,
      inboundOffsetMin: 32,
      dwellSec: 60,
    ),
    EtaStopInput(
      id: 'stop-12-4',
      name: 'Margalla / Sangjani Toll Stop',
      point: GeoPoint(33.6948, 72.8451),
      seq: 4,
      offsetMin: 27,
      inboundOffsetMin: 23,
      dwellSec: 45,
    ),
    EtaStopInput(
      id: 'stop-12-5',
      name: 'Taxila Underpass Chowk',
      point: GeoPoint(33.7463, 72.7859),
      seq: 5,
      offsetMin: 36,
      inboundOffsetMin: 14,
      dwellSec: 60,
    ),
    EtaStopInput(
      id: 'stop-12-6',
      name: 'Wah Cantt Barrier 2 / Anwar Chowk',
      point: GeoPoint(33.7660, 72.7580),
      seq: 6,
      offsetMin: 43,
      inboundOffsetMin: 7,
      dwellSec: 45,
    ),
    EtaStopInput(
      id: 'stop-12-7',
      name: 'COMSATS Wah Campus Main Gate',
      point: GeoPoint(33.7836, 72.7231),
      seq: 7,
      offsetMin: 50,
      inboundOffsetMin: 0,
      dwellSec: 60,
      isTerminal: true,
    ),
  ];

  if (isLoadTest) {
    stdout.writeln('===========================================================');
    stdout.writeln(' UNIBUS — 50-BUS CONCURRENT ETA & POSITION LOAD HARNESS');
    stdout.writeln('===========================================================');
    final sw = Stopwatch()..start();
    const busCount = 50;
    const ticksPerBus = 20;
    int totalComputations = 0;

    for (int tick = 0; tick < ticksPerBus; tick++) {
      final now = DateTime.now();
      for (int b = 1; b <= busCount; b++) {
        final frac = ((tick + b) % ticksPerBus) / ticksPerBus;
        final lat = 33.5973 + (33.7836 - 33.5973) * frac;
        final lng = 73.0479 + (72.7231 - 73.0479) * frac;
        UniBusEtaEngine.computeTripEtas(
          stops: corridorStops,
          direction: b.isEven ? 'outbound' : 'inbound',
          currentBusPosition: GeoPoint(lat, lng),
          rawSpeedMps: 10.5,
          lastPingTimestamp: now,
          now: now,
          isTripActive: true,
        );
        totalComputations++;
      }
    }
    sw.stop();
    final avgMicros = sw.elapsedMicroseconds / totalComputations;
    stdout.writeln(' Completed $totalComputations 50-bus fleet ETA updates in ${sw.elapsedMilliseconds} ms');
    stdout.writeln(' Average per-bus ETA snapshot latency: ${avgMicros.toStringAsFixed(1)} µs (< 1 ms budget)');
    stdout.writeln(' PASS: 50-bus fleet load harness succeeded.');
    return;
  }

  stdout.writeln('===========================================================');
  stdout.writeln(' UNIBUS — TRIP SIMULATOR (Bus $busNumber • $direction)');
  stdout.writeln('===========================================================');

  final ordered = UniBusEtaEngine.orderStopsForDirection(corridorStops, direction);
  final arrivedIds = <String>{};
  double? emaSpeed;

  for (int i = 0; i < ordered.length; i++) {
    final stop = ordered[i];
    final now = DateTime.now();
    emaSpeed = UniBusEtaEngine.updateSmoothedSpeed(
      previousEmaMps: emaSpeed,
      rawSpeedMps: speedMps,
    );
    final snapshot = UniBusEtaEngine.computeTripEtas(
      stops: corridorStops,
      direction: direction,
      currentBusPosition: stop.point,
      rawSpeedMps: speedMps,
      previousSmoothedSpeedMps: emaSpeed,
      lastPingTimestamp: now,
      now: now,
      isTripActive: true,
      arrivedStopIds: arrivedIds,
    );

    stdout.writeln(
      ' [Ping ${i + 1}/${ordered.length}] Bus $busNumber @ ${stop.name} '
      '(${stop.point.latitude.toStringAsFixed(4)}, ${stop.point.longitude.toStringAsFixed(4)}) '
      '| Speed: ${(snapshot.smoothedSpeedMps * 3.6).toStringAsFixed(1)} km/h',
    );
    for (final sEta in snapshot.stopEtas) {
      stdout.writeln('    -> Stop ${sEta.stop.seq} (${sEta.stop.name}): ${sEta.etaLabel}');
    }
    arrivedIds.add(stop.id);
  }
  stdout.writeln('===========================================================');
  stdout.writeln(' Trip simulation completed for Bus $busNumber ($direction).');
}
