import 'dart:math' as math;

import '../constants.dart';
import '../geo_utils.dart';

/// Represents a route stop input for the pure-Dart ETA Engine.
class EtaStopInput {
  const EtaStopInput({
    required this.id,
    required this.name,
    required this.point,
    required this.seq,
    required this.offsetMin,
    this.inboundOffsetMin,
    this.dwellSec = kDefaultStopDwellSec,
    this.isTerminal = false,
  });

  final String id;
  final String name;
  final GeoPoint point;
  final int seq;
  final int offsetMin;
  final int? inboundOffsetMin;
  final int dwellSec;
  final bool isTerminal;
}

/// Live or scheduled status of a bus trip.
enum BusLiveState {
  notStarted,
  onTime,
  delayed,
  signalLost,
  completed,
}

/// Computed ETA and status for a single stop along the trip.
class StopEtaResult {
  const StopEtaResult({
    required this.stop,
    required this.effectiveOrderIndex,
    required this.isPassed,
    required this.isNextStop,
    required this.distanceRemainingMeters,
    required this.etaSeconds,
    required this.etaMinutesRounded,
    required this.etaLabel,
    required this.scheduledTimeLabel,
    required this.isLive,
    this.isStale = false,
  });

  final EtaStopInput stop;
  final int effectiveOrderIndex;
  final bool isPassed;
  final bool isNextStop;
  final double distanceRemainingMeters;
  final int etaSeconds;
  final int etaMinutesRounded;

  /// Human-readable label: `"Passed"`, `"Arriving"`, `"~6 min"`, `"Scheduled 7:40 AM"`, etc.
  final String etaLabel;
  final String scheduledTimeLabel;
  final bool isLive;
  final bool isStale;
}

/// Complete snapshot returned by [UniBusEtaEngine.computeTripEtas].
class TripEtaSnapshot {
  const TripEtaSnapshot({
    required this.direction,
    required this.liveState,
    required this.smoothedSpeedMps,
    required this.snappedPoint,
    required this.progressAlongRouteMeters,
    required this.totalRouteMeters,
    required this.isOffRoute,
    required this.isStale,
    required this.isSignalLost,
    required this.stopEtas,
    this.nextStop,
    this.delayMinutes = 0,
    this.lastUpdatedAgoSeconds = 0,
  });

  final String direction; // 'outbound' | 'inbound'
  final BusLiveState liveState;
  final double smoothedSpeedMps;
  final GeoPoint snappedPoint;
  final double progressAlongRouteMeters;
  final double totalRouteMeters;
  final bool isOffRoute;
  final bool isStale;
  final bool isSignalLost;
  final List<StopEtaResult> stopEtas;
  final StopEtaResult? nextStop;
  final int delayMinutes;
  final int lastUpdatedAgoSeconds;

  double get completionRatio {
    if (totalRouteMeters <= 1.0) return 0.0;
    return (progressAlongRouteMeters / totalRouteMeters).clamp(0.0, 1.0);
  }
}

/// Catch-up travel mode for a student who missed their boarding stop.
enum CatchUpTravelMode {
  walk,
  ride,
}

/// Verdict for catching the bus at a downstream stop.
enum CatchUpVerdict {
  canMakeIt, // slack > 2 min
  tight, // slack 0..2 min
  cannotMakeIt, // slack < 0
}

/// Computed catch-up evaluation for a single remaining stop.
class CatchUpStopOption {
  const CatchUpStopOption({
    required this.stopEta,
    required this.studentDistanceMeters,
    required this.studentTravelSeconds,
    required this.studentTravelMinutes,
    required this.busEtaSeconds,
    required this.busEtaMinutes,
    required this.slackSeconds,
    required this.slackMinutes,
    required this.verdict,
    required this.verdictLabel,
    this.isRecommended = false,
  });

  final StopEtaResult stopEta;
  final double studentDistanceMeters;
  final int studentTravelSeconds;
  final int studentTravelMinutes;
  final int busEtaSeconds;
  final int busEtaMinutes;
  final int slackSeconds;
  final double slackMinutes;
  final CatchUpVerdict verdict;
  final String verdictLabel;
  final bool isRecommended;

  CatchUpStopOption copyWith({bool? isRecommended}) {
    return CatchUpStopOption(
      stopEta: stopEta,
      studentDistanceMeters: studentDistanceMeters,
      studentTravelSeconds: studentTravelSeconds,
      studentTravelMinutes: studentTravelMinutes,
      busEtaSeconds: busEtaSeconds,
      busEtaMinutes: busEtaMinutes,
      slackSeconds: slackSeconds,
      slackMinutes: slackMinutes,
      verdict: verdict,
      verdictLabel: verdictLabel,
      isRecommended: isRecommended ?? this.isRecommended,
    );
  }
}

/// Pure-Dart ETA Engine and "Missed the Bus?" Catch-Up Calculator.
///
/// Features:
/// - Orders stops by `seq` for `outbound` and reverses `seq` for `inbound`.
/// - Snaps bus position to the active route polyline with hysteresis and monotonic
///   progress enforcement unless the bus moves > 100m backward.
/// - Off-route fallback (`distanceFromPolyline > 100m`): uses `haversine * 1.3`.
/// - Exponential moving average speed smoothing (`alpha = 0.3`), clamped to
///   `[4.0, 20.0] m/s`, falling back to `8.3 m/s` (`~30 km/h`) when speed < `1.5 m/s`.
/// - Adds `dwell_sec` for every intermediate stop between the bus and stop `i`.
/// - Staleness (`> 90s`) and signal lost (`> 300s`) classification.
class UniBusEtaEngine {
  UniBusEtaEngine._();

  /// Updates the EMA smoothed speed from a new GPS speed reading (in m/s).
  static double updateSmoothedSpeed({
    required double? previousEmaMps,
    required double? rawSpeedMps,
  }) {
    final baseline = previousEmaMps ?? kEtaDefaultSpeedMps;
    if (rawSpeedMps == null || rawSpeedMps.isNaN || rawSpeedMps < 1.5) {
      return baseline.clamp(kEtaMinSpeedMps, kEtaMaxSpeedMps);
    }
    final clampedRaw = rawSpeedMps.clamp(kEtaMinSpeedMps, kEtaMaxSpeedMps);
    if (previousEmaMps == null) {
      return clampedRaw;
    }
    final nextEma =
        (kEtaEmaAlpha * clampedRaw) + ((1.0 - kEtaEmaAlpha) * previousEmaMps);
    return nextEma.clamp(kEtaMinSpeedMps, kEtaMaxSpeedMps);
  }

  /// Orders stops according to trip direction (`outbound` = ascending `seq`,
  /// `inbound` = descending `seq`).
  static List<EtaStopInput> orderStopsForDirection(
    List<EtaStopInput> stops,
    String direction,
  ) {
    final copy = List<EtaStopInput>.from(stops);
    copy.sort((a, b) => a.seq.compareTo(b.seq));
    if (direction.toLowerCase() == 'inbound') {
      return copy.reversed.toList();
    }
    return copy;
  }

  /// Builds a route polyline for the given direction. If [explicitGeometry] is empty,
  /// connects the ordered stops directly.
  static List<GeoPoint> effectivePolyline({
    required List<GeoPoint> explicitGeometry,
    required List<EtaStopInput> orderedStops,
  }) {
    if (explicitGeometry.length >= 2) {
      return explicitGeometry;
    }
    if (orderedStops.length >= 2) {
      return orderedStops.map((s) => s.point).toList();
    }
    if (orderedStops.length == 1) {
      return [orderedStops.first.point, orderedStops.first.point];
    }
    return const [];
  }

  /// Computes cumulative distance along [polyline] for each vertex.
  static List<double> cumulativeVertexDistances(List<GeoPoint> polyline) {
    if (polyline.isEmpty) return const [];
    final cum = List<double>.filled(polyline.length, 0.0);
    double total = 0.0;
    for (int i = 1; i < polyline.length; i++) {
      total += GeoUtils.haversineDistanceMeters(polyline[i - 1], polyline[i]);
      cum[i] = total;
    }
    return cum;
  }

  /// Projects [point] onto [polyline] and returns its distance along the polyline
  /// from the start, plus its perpendicular off-route distance.
  static ({
    GeoPoint snappedPoint,
    double distanceAlongMeters,
    double offRouteMeters,
    int segmentIndex,
  }) projectOntoPolyline(
    GeoPoint point,
    List<GeoPoint> polyline, {
    int? preferredSegmentIndex,
  }) {
    if (polyline.isEmpty) {
      return (
        snappedPoint: point,
        distanceAlongMeters: 0.0,
        offRouteMeters: 0.0,
        segmentIndex: 0,
      );
    }
    if (polyline.length == 1) {
      final d = GeoUtils.haversineDistanceMeters(point, polyline.first);
      return (
        snappedPoint: polyline.first,
        distanceAlongMeters: 0.0,
        offRouteMeters: d,
        segmentIndex: 0,
      );
    }

    final cum = cumulativeVertexDistances(polyline);
    final snap = GeoUtils.snapToPolyline(
      point,
      polyline,
      previousSegmentIndex: preferredSegmentIndex,
    );
    final segIdx = snap.segmentIndex.clamp(0, polyline.length - 2);
    final segStartDist = cum[segIdx];
    final offsetOnSeg = GeoUtils.haversineDistanceMeters(
      polyline[segIdx],
      snap.snappedPoint,
    );

    return (
      snappedPoint: snap.snappedPoint,
      distanceAlongMeters: segStartDist + offsetOnSeg,
      offRouteMeters: snap.distanceFromPolylineMeters,
      segmentIndex: segIdx,
    );
  }

  /// Computes full live or scheduled ETAs for every stop on the route.
  static TripEtaSnapshot computeTripEtas({
    required List<EtaStopInput> stops,
    required String direction,
    List<GeoPoint> routePolyline = const [],
    GeoPoint? currentBusPosition,
    double? rawSpeedMps,
    double? previousSmoothedSpeedMps,
    double? previousProgressAlongMeters,
    int? previousSegmentIndex,
    DateTime? lastPingTimestamp,
    DateTime? now,
    bool isTripActive = false,
    String? scheduledStartTimeHhMm,
    int currentStopSeq = 0,
    Set<String> arrivedStopIds = const {},
    int reportedDelayMinutes = 0,
  }) {
    final orderedStops = orderStopsForDirection(stops, direction);
    final poly = effectivePolyline(
      explicitGeometry: routePolyline,
      orderedStops: orderedStops,
    );
    final cumVertices = cumulativeVertexDistances(poly);
    final totalRouteMeters =
        cumVertices.isNotEmpty ? cumVertices.last : 0.0;

    final currentTime = now ?? DateTime.now();
    final pingAgeSec = lastPingTimestamp != null
        ? math.max(0, currentTime.difference(lastPingTimestamp).inSeconds)
        : 0;

    final isStale = isTripActive &&
        lastPingTimestamp != null &&
        pingAgeSec > kPingStaleThresholdSec;
    final isSignalLost = isTripActive &&
        lastPingTimestamp != null &&
        pingAgeSec > kPingSignalLostThresholdSec;

    final smoothedSpeed = updateSmoothedSpeed(
      previousEmaMps: previousSmoothedSpeedMps,
      rawSpeedMps: rawSpeedMps,
    );

    // Pre-project each stop onto the polyline so stop progress is monotonically increasing.
    final stopDistancesAlong = <double>[];
    double lastStopAlong = 0.0;
    for (int i = 0; i < orderedStops.length; i++) {
      final proj = projectOntoPolyline(orderedStops[i].point, poly);
      final monotonicAlong = math.max(lastStopAlong, proj.distanceAlongMeters);
      stopDistancesAlong.add(monotonicAlong);
      lastStopAlong = monotonicAlong;
    }

    // If trip is not active or we have no live GPS ping, return scheduled ETAs.
    if (!isTripActive || currentBusPosition == null) {
      final scheduledResults = <StopEtaResult>[];
      final totalScheduledMax = orderedStops.isEmpty
          ? 0
          : orderedStops
              .map((s) => s.offsetMin)
              .reduce((a, b) => a > b ? a : b);

      for (int i = 0; i < orderedStops.length; i++) {
        final stop = orderedStops[i];
        final effectiveOffsetMin = direction.toLowerCase() == 'inbound'
            ? (stop.inboundOffsetMin ??
                math.max(0, totalScheduledMax - stop.offsetMin))
            : stop.offsetMin;
        final schedLabel = _formatScheduledTimeLabel(
          scheduledStartTimeHhMm,
          effectiveOffsetMin,
        );
        scheduledResults.add(
          StopEtaResult(
            stop: stop,
            effectiveOrderIndex: i,
            isPassed: false,
            isNextStop: i == 0,
            distanceRemainingMeters:
                stopDistancesAlong.isNotEmpty ? stopDistancesAlong[i] : 0.0,
            etaSeconds: effectiveOffsetMin * 60,
            etaMinutesRounded: effectiveOffsetMin,
            etaLabel: schedLabel.isNotEmpty
                ? 'Scheduled $schedLabel'
                : '+$effectiveOffsetMin min',
            scheduledTimeLabel: schedLabel,
            isLive: false,
          ),
        );
      }

      return TripEtaSnapshot(
        direction: direction,
        liveState: BusLiveState.notStarted,
        smoothedSpeedMps: smoothedSpeed,
        snappedPoint: orderedStops.isNotEmpty
            ? orderedStops.first.point
            : const GeoPoint(33.7836, 72.7231),
        progressAlongRouteMeters: 0.0,
        totalRouteMeters: totalRouteMeters,
        isOffRoute: false,
        isStale: false,
        isSignalLost: false,
        stopEtas: scheduledResults,
        nextStop: scheduledResults.isNotEmpty ? scheduledResults.first : null,
        delayMinutes: reportedDelayMinutes,
        lastUpdatedAgoSeconds: pingAgeSec,
      );
    }

    // Project live bus position onto polyline
    final busProj = projectOntoPolyline(
      currentBusPosition,
      poly,
      preferredSegmentIndex: previousSegmentIndex,
    );
    final isOffRoute = busProj.offRouteMeters > kOffRouteThresholdMeters;

    // Enforce monotonic progress along the route unless the bus clearly moved backward > 100m
    double busProgressMeters = busProj.distanceAlongMeters;
    if (previousProgressAlongMeters != null) {
      final delta = busProgressMeters - previousProgressAlongMeters;
      if (delta < 0 && delta.abs() <= 100.0) {
        busProgressMeters = previousProgressAlongMeters;
      }
    }

    final totalScheduledMax = orderedStops.isEmpty
        ? 0
        : orderedStops.map((s) => s.offsetMin).reduce((a, b) => a > b ? a : b);

    // Determine which stops are already passed
    int firstUpcomingIndex = orderedStops.length;
    for (int i = 0; i < orderedStops.length; i++) {
      final stop = orderedStops[i];
      final explicitlyArrived = arrivedStopIds.contains(stop.id);
      final passedBySeq = currentStopSeq > 0 &&
          (direction.toLowerCase() == 'outbound'
              ? stop.seq <= currentStopSeq
              : stop.seq >= currentStopSeq);
      // Also consider a stop passed if the bus has progressed at least 35m beyond it
      // (unless it is the final terminal stop).
      final passedByDistance = (i < orderedStops.length - 1) &&
          (busProgressMeters > stopDistancesAlong[i] + 35.0);

      if (!explicitlyArrived && !passedBySeq && !passedByDistance) {
        firstUpcomingIndex = i;
        break;
      }
    }

    final stopResults = <StopEtaResult>[];
    int cumulativeDwellSeconds = 0;

    for (int i = 0; i < orderedStops.length; i++) {
      final stop = orderedStops[i];
      final effectiveOffsetMin = direction.toLowerCase() == 'inbound'
          ? (stop.inboundOffsetMin ??
              math.max(0, totalScheduledMax - stop.offsetMin))
          : stop.offsetMin;
      final schedLabel = _formatScheduledTimeLabel(
        scheduledStartTimeHhMm,
        effectiveOffsetMin,
      );

      if (i < firstUpcomingIndex) {
        stopResults.add(
          StopEtaResult(
            stop: stop,
            effectiveOrderIndex: i,
            isPassed: true,
            isNextStop: false,
            distanceRemainingMeters: 0.0,
            etaSeconds: 0,
            etaMinutesRounded: 0,
            etaLabel: 'Passed',
            scheduledTimeLabel: schedLabel,
            isLive: true,
            isStale: isStale,
          ),
        );
        continue;
      }

      final isNext = i == firstUpcomingIndex;
      double remainingDistMeters;
      if (isOffRoute) {
        remainingDistMeters = GeoUtils.haversineDistanceMeters(
              currentBusPosition,
              stop.point,
            ) *
            kOffRouteDetourFactor;
      } else {
        remainingDistMeters =
            math.max(0.0, stopDistancesAlong[i] - busProgressMeters);
        // Fallback if stops have identical polyline projection
        if (remainingDistMeters < 5.0) {
          remainingDistMeters = GeoUtils.haversineDistanceMeters(
            currentBusPosition,
            stop.point,
          );
        }
      }

      final travelSec = (remainingDistMeters / smoothedSpeed).round();
      final totalEtaSec =
          travelSec + cumulativeDwellSeconds + (reportedDelayMinutes * 60);
      final etaMinRounded = (totalEtaSec / 60.0).ceil();

      String etaLabel;
      if (totalEtaSec < 60 || remainingDistMeters <= kStopArrivalRadiusMeters) {
        etaLabel = 'Arriving';
      } else {
        etaLabel = '~$etaMinRounded min';
      }
      if (isStale && !isSignalLost) {
        etaLabel = '$etaLabel (last seen ${_formatAgoShort(pingAgeSec)})';
      }

      stopResults.add(
        StopEtaResult(
          stop: stop,
          effectiveOrderIndex: i,
          isPassed: false,
          isNextStop: isNext,
          distanceRemainingMeters: remainingDistMeters,
          etaSeconds: totalEtaSec,
          etaMinutesRounded: totalEtaSec < 60 ? 0 : etaMinRounded,
          etaLabel: etaLabel,
          scheduledTimeLabel: schedLabel,
          isLive: true,
          isStale: isStale,
        ),
      );

      // Accumulate dwell time of this intermediate stop for subsequent downstream stops
      cumulativeDwellSeconds += stop.dwellSec;
    }

    final nextStopResult = firstUpcomingIndex < stopResults.length
        ? stopResults[firstUpcomingIndex]
        : null;

    BusLiveState liveState;
    if (isSignalLost) {
      liveState = BusLiveState.signalLost;
    } else if (firstUpcomingIndex >= orderedStops.length) {
      liveState = BusLiveState.completed;
    } else if (reportedDelayMinutes >= 5) {
      liveState = BusLiveState.delayed;
    } else {
      liveState = BusLiveState.onTime;
    }

    return TripEtaSnapshot(
      direction: direction,
      liveState: liveState,
      smoothedSpeedMps: smoothedSpeed,
      snappedPoint: isOffRoute ? currentBusPosition : busProj.snappedPoint,
      progressAlongRouteMeters: busProgressMeters,
      totalRouteMeters: totalRouteMeters,
      isOffRoute: isOffRoute,
      isStale: isStale,
      isSignalLost: isSignalLost,
      stopEtas: stopResults,
      nextStop: nextStopResult,
      delayMinutes: reportedDelayMinutes,
      lastUpdatedAgoSeconds: pingAgeSec,
    );
  }

  /// Computes "Missed the Bus?" catch-up recommendations for every remaining
  /// (not yet passed) stop on the route.
  ///
  /// Student's GPS location stays strictly on-device.
  static List<CatchUpStopOption> computeCatchUpOptions({
    required GeoPoint studentLocation,
    required List<StopEtaResult> stopEtas,
    required CatchUpTravelMode mode,
  }) {
    final speedMps =
        mode == CatchUpTravelMode.walk ? kCatchUpWalkSpeedMps : kCatchUpRideSpeedMps;

    final remainingStops = stopEtas.where((s) => !s.isPassed).toList();
    if (remainingStops.isEmpty) return const [];

    final rawOptions = <CatchUpStopOption>[];
    int? bestRecommendedIndex;
    int bestEarliestBusEta = 1 << 30;

    for (int i = 0; i < remainingStops.length; i++) {
      final stopEta = remainingStops[i];
      final straightDist = GeoUtils.haversineDistanceMeters(
        studentLocation,
        stopEta.stop.point,
      );
      final effectiveRoadDist = straightDist * kCatchUpDetourFactor;
      final studentTravelSec = (effectiveRoadDist / speedMps).round();
      final studentTravelMin = (studentTravelSec / 60.0).ceil();

      final busEtaSec = stopEta.etaSeconds;
      final busEtaMin = stopEta.etaMinutesRounded;

      final slackSec = busEtaSec - studentTravelSec;
      final slackMin = slackSec / 60.0;

      CatchUpVerdict verdict;
      String verdictLabel;
      if (slackSec > 120) {
        verdict = CatchUpVerdict.canMakeIt;
        verdictLabel = 'Can make it (+${slackMin.round()} min buffer)';
        if (busEtaSec < bestEarliestBusEta) {
          bestEarliestBusEta = busEtaSec;
          bestRecommendedIndex = i;
        }
      } else if (slackSec >= 0) {
        verdict = CatchUpVerdict.tight;
        verdictLabel = 'Tight (${slackMin.toStringAsFixed(1)} min buffer)';
      } else {
        verdict = CatchUpVerdict.cannotMakeIt;
        verdictLabel = "Can't make it (${slackMin.abs().ceil()} min late)";
      }

      rawOptions.add(
        CatchUpStopOption(
          stopEta: stopEta,
          studentDistanceMeters: effectiveRoadDist,
          studentTravelSeconds: studentTravelSec,
          studentTravelMinutes: studentTravelMin,
          busEtaSeconds: busEtaSec,
          busEtaMinutes: busEtaMin,
          slackSeconds: slackSec,
          slackMinutes: slackMin,
          verdict: verdict,
          verdictLabel: verdictLabel,
        ),
      );
    }

    // If no stop had slack > 2 min, recommend the earliest "Tight" stop if available
    if (bestRecommendedIndex == null) {
      for (int i = 0; i < rawOptions.length; i++) {
        if (rawOptions[i].verdict == CatchUpVerdict.tight) {
          bestRecommendedIndex = i;
          break;
        }
      }
    }

    if (bestRecommendedIndex != null) {
      rawOptions[bestRecommendedIndex] =
          rawOptions[bestRecommendedIndex].copyWith(isRecommended: true);
    }

    return rawOptions;
  }

  static String _formatScheduledTimeLabel(
    String? startTimeHhMm,
    int offsetMinutes,
  ) {
    if (startTimeHhMm == null || startTimeHhMm.trim().isEmpty) {
      return '';
    }
    final parts = startTimeHhMm.trim().split(':');
    if (parts.length < 2) return '';
    final h = int.tryParse(parts[0]);
    final m = int.tryParse(parts[1]);
    if (h == null || m == null) return '';

    final totalMinutes = (h * 60 + m + offsetMinutes) % (24 * 60);
    final hour24 = totalMinutes ~/ 60;
    final minute = totalMinutes % 60;
    final period = hour24 >= 12 ? 'PM' : 'AM';
    final hour12 = hour24 % 12 == 0 ? 12 : hour24 % 12;
    final minStr = minute.toString().padLeft(2, '0');
    return '$hour12:$minStr $period';
  }

  static String _formatAgoShort(int seconds) {
    if (seconds < 60) return '${seconds}s ago';
    final mins = seconds ~/ 60;
    return '${mins}m ago';
  }
}
