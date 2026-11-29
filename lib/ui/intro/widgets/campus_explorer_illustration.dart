import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../theme/campus_theme.dart';

/// Vibrant, container-free Welcome screen hero animation for UniBus:
/// A stylized University Bus cruising smoothly along an animated campus route
/// ribbon with rolling alloy wheels, glowing LED destination header ("BUS 12"),
/// panoramic tinted windows, a roof GPS transponder streaming signal arcs, and
/// a bold animated GPS Location Pin with expanding radar rings hovering directly
/// above the bus — rendered with zero blur filters for silky 60/120 FPS motion.
class CampusExplorerIllustration extends StatefulWidget {
  const CampusExplorerIllustration({
    super.key,
    this.size = 260,
  });

  final double size;

  @override
  State<CampusExplorerIllustration> createState() =>
      _CampusExplorerIllustrationState();
}

/// Alias for semantic clarity in UniBus screens.
typedef BusExplorerIllustration = CampusExplorerIllustration;

class _CampusExplorerIllustrationState extends State<CampusExplorerIllustration>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 4200),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _controller.stop();
      _controller.value = 0.25;
    } else if (!_controller.isAnimating) {
      _controller.repeat();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: widget.size,
      height: widget.size * 1.06,
      child: RepaintBoundary(
        child: AnimatedBuilder(
          animation: _controller,
          builder: (context, _) {
            return CustomPaint(
              painter: _UniversityBusGpsPainter(t: _controller.value),
            );
          },
        ),
      ),
    );
  }
}

class _UniversityBusGpsPainter extends CustomPainter {
  const _UniversityBusGpsPainter({required this.t});

  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final angle = t * math.pi * 2;

    // Periodic motion signals for suspension bounce, wheel spin, and floating GPS pin
    final busBounce = math.sin(angle * 2) * (h * 0.0085);
    final wheelSpin = angle * 3.0;
    final pinFloat = math.sin(angle) * (h * 0.024);
    final pulseWave = (t * 2.0) % 1.0;
    final roadDashShift = (t * 3.0) % 1.0;
    final starSpin = math.sin(angle * 0.5) * 0.28;

    final strokeW = (w * 0.0088).clamp(1.4, 2.3);
    final inkStroke = Paint()
      ..color = CampusColors.spaceIndigo
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeW
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final thinStroke = Paint()
      ..color = CampusColors.spaceIndigo.withValues(alpha: 0.72)
      ..style = PaintingStyle.stroke
      ..strokeWidth = (strokeW * 0.72).clamp(1.0, 1.6)
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final inkFill = Paint()..color = CampusColors.spaceIndigo;
    final whiteFill = Paint()..color = CampusColors.surfaceCard;

    // 1. Airy decorative floating aura rings & sparkles (matching Campus theme)
    canvas.drawCircle(
      Offset(w * 0.50, h * 0.58),
      w * 0.41,
      Paint()..color = Colors.white.withValues(alpha: 0.20),
    );
    canvas.drawCircle(
      Offset(w * 0.50, h * 0.58),
      w * 0.32,
      Paint()
        ..color = Colors.white.withValues(alpha: 0.34)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2,
    );

    // Sweeping route polyline ribbon curving beneath and behind the bus
    final routeRibbon = Path()
      ..moveTo(w * 0.06, h * 0.79)
      ..cubicTo(
        w * 0.28,
        h * 0.72,
        w * 0.72,
        h * 0.85,
        w * 0.94,
        h * 0.76,
      );
    canvas.drawPath(
      routeRibbon,
      Paint()
        ..color = Colors.white.withValues(alpha: 0.55)
        ..style = PaintingStyle.stroke
        ..strokeWidth = w * 0.044
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawPath(
      routeRibbon,
      Paint()
        ..color = CampusColors.amethyst.withValues(alpha: 0.34)
        ..style = PaintingStyle.stroke
        ..strokeWidth = w * 0.014
        ..strokeCap = StrokeCap.round,
    );

    // Floating crisp white 8-point compass starbursts & golden stop beacon
    _paintStarburst(
      canvas: canvas,
      center: Offset(w * 0.87, h * 0.31 - busBounce * 0.9),
      outerRadius: w * 0.068,
      innerRadius: w * 0.020,
      rotation: starSpin,
      color: Colors.white.withValues(alpha: 0.94),
    );
    _paintStarburst(
      canvas: canvas,
      center: Offset(w * 0.14, h * 0.29 + pinFloat * 0.5),
      outerRadius: w * 0.044,
      innerRadius: w * 0.013,
      rotation: -starSpin * 1.2,
      color: Colors.white.withValues(alpha: 0.84),
    );
    canvas.drawCircle(
      Offset(w * 0.82, h * 0.18 - pinFloat * 0.6),
      w * 0.021,
      Paint()..color = CampusColors.pinGold.withValues(alpha: 0.92),
    );

    // 2. Bold Animated GPS Location Pin Floating Directly Above the University Bus
    final pinCenter = Offset(w * 0.50, h * 0.155 + pinFloat);
    _paintGpsPinAboveBus(
      canvas: canvas,
      w: w,
      pinCenter: pinCenter,
      pulseWave: pulseWave,
      inkStroke: inkStroke,
      whiteFill: whiteFill,
    );

    // Animated curved GPS telemetry dots rising from Bus roof transponder to GPS pin
    _paintSignalArc(
      canvas: canvas,
      start: Offset(w * 0.56, h * 0.445 + busBounce),
      end: Offset(w * 0.51, h * 0.265 + pinFloat),
      t: t,
    );

    // Ground shadow & animated road surface beneath the bus wheels
    final shadowScale = 1.0 - (busBounce / (h * 0.10));
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(w * 0.50, h * 0.865),
        width: w * 0.78 * shadowScale,
        height: h * 0.044,
      ),
      Paint()..color = CampusColors.spaceIndigo.withValues(alpha: 0.18),
    );

    // Animated passing road lane dashes under the bus
    for (int i = 0; i < 4; i++) {
      final prog = ((i / 4.0) - roadDashShift) % 1.0;
      final norm = prog < 0 ? prog + 1.0 : prog;
      final dashX = w * (0.14 + norm * 0.72);
      final dashAlpha = math.sin(norm * math.pi).clamp(0.0, 1.0) * 0.55;
      canvas.drawLine(
        Offset(dashX - w * 0.035, h * 0.865),
        Offset(dashX + w * 0.035, h * 0.865),
        Paint()
          ..color = Colors.white.withValues(alpha: dashAlpha)
          ..strokeWidth = 2.4
          ..strokeCap = StrokeCap.round,
      );
    }

    // 3. Stylized Modern University Bus (facing right with perspective depth)
    canvas.save();
    canvas.translate(0, busBounce);

    // Warm golden headlight beam cone projecting forward on the right
    final beamPath = Path()
      ..moveTo(w * 0.855, h * 0.695)
      ..lineTo(w * 0.985, h * 0.640)
      ..lineTo(w * 0.985, h * 0.770)
      ..lineTo(w * 0.855, h * 0.735)
      ..close();
    canvas.drawPath(
      beamPath,
      Paint()..color = CampusColors.pinGold.withValues(alpha: 0.26),
    );

    // Roof A/C pod & GPS telemetry dome on top of bus
    final acPod = RRect.fromRectAndCorners(
      Rect.fromLTWH(w * 0.25, h * 0.448, w * 0.22, h * 0.034),
      topLeft: Radius.circular(w * 0.024),
      topRight: Radius.circular(w * 0.024),
    );
    canvas.drawRRect(acPod, Paint()..color = CampusColors.lavenderVeil);
    canvas.drawRRect(acPod, inkStroke);

    final gpsDome = RRect.fromRectAndCorners(
      Rect.fromLTWH(w * 0.52, h * 0.442, w * 0.095, h * 0.038),
      topLeft: Radius.circular(w * 0.03),
      topRight: Radius.circular(w * 0.03),
    );
    canvas.drawRRect(gpsDome, Paint()..color = CampusColors.amethyst);
    canvas.drawRRect(gpsDome, inkStroke);
    // Blinking GPS beacon LED on roof dome
    final beaconPulse = 0.55 + 0.45 * math.sin(angle * 3);
    canvas.drawCircle(
      Offset(w * 0.567, h * 0.456),
      w * 0.011,
      Paint()..color = CampusColors.pinGold.withValues(alpha: beaconPulse),
    );

    // Main Bus Body shell (crisp white card upper + vibrant Amethyst lower livery)
    final busRect = Rect.fromLTWH(w * 0.13, h * 0.476, w * 0.73, h * 0.305);
    final busRRect = RRect.fromRectAndCorners(
      busRect,
      topLeft: Radius.circular(w * 0.055),
      topRight: Radius.circular(w * 0.078),
      bottomLeft: Radius.circular(w * 0.036),
      bottomRight: Radius.circular(w * 0.042),
    );
    canvas.drawRRect(busRRect, whiteFill);

    // Lower Amethyst & Space-Indigo university livery skirt
    canvas.save();
    canvas.clipRRect(busRRect);
    final skirtPath = Path()
      ..moveTo(w * 0.12, h * 0.658)
      ..lineTo(w * 0.64, h * 0.658)
      ..quadraticBezierTo(w * 0.72, h * 0.658, w * 0.76, h * 0.688)
      ..lineTo(w * 0.87, h * 0.688)
      ..lineTo(w * 0.87, h * 0.79)
      ..lineTo(w * 0.12, h * 0.79)
      ..close();
    canvas.drawPath(skirtPath, Paint()..color = CampusColors.amethyst);

    // Dynamic golden speed stripe along the bus flank
    final goldStripe = Path()
      ..moveTo(w * 0.13, h * 0.655)
      ..lineTo(w * 0.66, h * 0.655)
      ..lineTo(w * 0.73, h * 0.682)
      ..lineTo(w * 0.858, h * 0.682);
    canvas.drawPath(
      goldStripe,
      Paint()
        ..color = CampusColors.pinGold
        ..style = PaintingStyle.stroke
        ..strokeWidth = w * 0.016
        ..strokeCap = StrokeCap.round,
    );
    canvas.restore();

    // Outer bus body stroke
    canvas.drawRRect(busRRect, inkStroke);

    // Top LED Destination Display Board ("UNI • 12")
    final ledBoard = RRect.fromRectAndRadius(
      Rect.fromLTWH(w * 0.645, h * 0.494, w * 0.165, h * 0.036),
      Radius.circular(w * 0.014),
    );
    canvas.drawRRect(ledBoard, inkFill);
    // Glowing golden LED route bars inside board
    canvas.drawCircle(
      Offset(w * 0.672, h * 0.512),
      w * 0.008,
      Paint()..color = CampusColors.pinGold,
    );
    canvas.drawLine(
      Offset(w * 0.692, h * 0.512),
      Offset(w * 0.742, h * 0.512),
      Paint()
        ..color = Colors.white
        ..strokeWidth = 2.2
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawLine(
      Offset(w * 0.758, h * 0.512),
      Offset(w * 0.790, h * 0.512),
      Paint()
        ..color = CampusColors.pinGold
        ..strokeWidth = 2.4
        ..strokeCap = StrokeCap.round,
    );

    // Panoramic Passenger Windows (3 bays) + Front Driver Windshield
    final windowPaint = Paint()..color = const Color(0xFFE7E2F8);
    final windowCoords = <Rect>[
      Rect.fromLTWH(w * 0.165, h * 0.534, w * 0.135, h * 0.098),
      Rect.fromLTWH(w * 0.320, h * 0.534, w * 0.135, h * 0.098),
      Rect.fromLTWH(w * 0.475, h * 0.534, w * 0.135, h * 0.098),
    ];

    for (final rect in windowCoords) {
      final winRRect = RRect.fromRectAndRadius(
        rect,
        Radius.circular(w * 0.022),
      );
      canvas.drawRRect(winRRect, windowPaint);
      canvas.drawRRect(winRRect, thinStroke);

      // Subtle diagonal glass glare reflection
      canvas.drawLine(
        Offset(rect.left + w * 0.022, rect.bottom - h * 0.018),
        Offset(rect.left + w * 0.068, rect.top + h * 0.018),
        Paint()
          ..color = Colors.white.withValues(alpha: 0.85)
          ..strokeWidth = 2.0
          ..strokeCap = StrokeCap.round,
      );
    }

    // Double Folding Passenger Entry Door + Driver Cockpit Window on right
    final doorRect = RRect.fromRectAndRadius(
      Rect.fromLTWH(w * 0.632, h * 0.542, w * 0.094, h * 0.198),
      Radius.circular(w * 0.018),
    );
    canvas.drawRRect(doorRect, Paint()..color = CampusColors.lavenderVeil);
    canvas.drawRRect(doorRect, thinStroke);
    // Center vertical door split line
    canvas.drawLine(
      Offset(w * 0.679, h * 0.544),
      Offset(w * 0.679, h * 0.738),
      thinStroke,
    );

    // Front wraparound driver windshield
    final windshield = RRect.fromRectAndCorners(
      Rect.fromLTWH(w * 0.744, h * 0.542, w * 0.104, h * 0.112),
      topLeft: Radius.circular(w * 0.018),
      topRight: Radius.circular(w * 0.044),
      bottomLeft: Radius.circular(w * 0.018),
      bottomRight: Radius.circular(w * 0.018),
    );
    canvas.drawRRect(windshield, windowPaint);
    canvas.drawRRect(windshield, thinStroke);

    // Exterior side mirror arm on front right
    final mirrorArm = Path()
      ..moveTo(w * 0.848, h * 0.558)
      ..lineTo(w * 0.884, h * 0.548)
      ..lineTo(w * 0.884, h * 0.592);
    canvas.drawPath(mirrorArm, inkStroke);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(w * 0.874, h * 0.578, w * 0.022, h * 0.042),
        Radius.circular(w * 0.008),
      ),
      inkFill,
    );

    // University Bus Number Pill Badge on flank ("BUS 12")
    final badgeRRect = RRect.fromRectAndRadius(
      Rect.fromLTWH(w * 0.315, h * 0.692, w * 0.165, h * 0.048),
      Radius.circular(w * 0.024),
    );
    canvas.drawRRect(badgeRRect, whiteFill);
    canvas.drawRRect(badgeRRect, thinStroke);
    canvas.drawCircle(
      Offset(w * 0.348, h * 0.716),
      w * 0.011,
      Paint()..color = CampusColors.amethyst,
    );
    canvas.drawLine(
      Offset(w * 0.374, h * 0.716),
      Offset(w * 0.452, h * 0.716),
      Paint()
        ..color = CampusColors.spaceIndigo
        ..strokeWidth = 2.6
        ..strokeCap = StrokeCap.round,
    );

    // Front LED Headlight & Rear Taillight
    final headlight = RRect.fromRectAndRadius(
      Rect.fromLTWH(w * 0.832, h * 0.704, w * 0.032, h * 0.032),
      Radius.circular(w * 0.010),
    );
    canvas.drawRRect(headlight, Paint()..color = CampusColors.pinGold);
    canvas.drawRRect(headlight, thinStroke);

    final taillight = RRect.fromRectAndRadius(
      Rect.fromLTWH(w * 0.124, h * 0.698, w * 0.020, h * 0.038),
      Radius.circular(w * 0.008),
    );
    canvas.drawRRect(taillight, Paint()..color = const Color(0xFFEF4444));
    canvas.drawRRect(taillight, thinStroke);

    // Front & Rear Bumpers
    final rearBumper = RRect.fromRectAndRadius(
      Rect.fromLTWH(w * 0.114, h * 0.744, w * 0.042, h * 0.026),
      Radius.circular(w * 0.012),
    );
    canvas.drawRRect(rearBumper, inkFill);

    final frontBumper = RRect.fromRectAndRadius(
      Rect.fromLTWH(w * 0.834, h * 0.744, w * 0.040, h * 0.026),
      Radius.circular(w * 0.012),
    );
    canvas.drawRRect(frontBumper, inkFill);

    // 4. Rolling Bus Wheels (Rear & Front) with Rotating Alloy Spokes
    _paintBusWheel(
      canvas: canvas,
      center: Offset(w * 0.275, h * 0.785),
      radius: w * 0.074,
      spinAngle: wheelSpin,
      inkStroke: inkStroke,
      whiteFill: whiteFill,
    );
    _paintBusWheel(
      canvas: canvas,
      center: Offset(w * 0.735, h * 0.785),
      radius: w * 0.074,
      spinAngle: wheelSpin,
      inkStroke: inkStroke,
      whiteFill: whiteFill,
    );

    canvas.restore();
  }

  void _paintBusWheel({
    required Canvas canvas,
    required Offset center,
    required double radius,
    required double spinAngle,
    required Paint inkStroke,
    required Paint whiteFill,
  }) {
    // Wheel arch cutout halo
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius * 1.18),
      math.pi,
      math.pi,
      false,
      Paint()
        ..color = CampusColors.spaceIndigo
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.4,
    );

    // Tire outer ring
    canvas.drawCircle(center, radius, Paint()..color = CampusColors.spaceIndigo);
    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..color = Colors.white.withValues(alpha: 0.30)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4,
    );

    // Inner alloy rim
    canvas.drawCircle(center, radius * 0.56, whiteFill);
    canvas.drawCircle(
      center,
      radius * 0.56,
      Paint()
        ..color = CampusColors.amethyst
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.8,
    );

    // Rotating wheel spokes
    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.rotate(spinAngle);
    final spokePaint = Paint()
      ..color = CampusColors.spaceIndigo
      ..strokeWidth = 1.8
      ..strokeCap = StrokeCap.round;
    for (int i = 0; i < 4; i++) {
      final a = i * (math.pi / 2);
      canvas.drawLine(
        Offset(math.cos(a) * radius * 0.18, math.sin(a) * radius * 0.18),
        Offset(math.cos(a) * radius * 0.48, math.sin(a) * radius * 0.48),
        spokePaint,
      );
    }
    canvas.restore();

    // Golden center hubcap
    canvas.drawCircle(
      center,
      radius * 0.18,
      Paint()..color = CampusColors.pinGold,
    );
  }

  void _paintGpsPinAboveBus({
    required Canvas canvas,
    required double w,
    required Offset pinCenter,
    required double pulseWave,
    required Paint inkStroke,
    required Paint whiteFill,
  }) {
    // Crisp expanding radar rings radiating behind the floating GPS pin
    for (var i = 0; i < 2; i++) {
      final wave = (pulseWave + i * 0.5) % 1.0;
      final ringRadius = w * (0.082 + wave * 0.155);
      final ringAlpha = (1.0 - wave) * 0.65;
      canvas.drawCircle(
        pinCenter,
        ringRadius,
        Paint()
          ..color = Colors.white.withValues(alpha: ringAlpha.clamp(0.0, 0.65))
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.8,
      );
    }

    // Soft translucent white halo behind pin (zero blur filter)
    canvas.drawCircle(
      pinCenter,
      w * 0.122,
      Paint()..color = Colors.white.withValues(alpha: 0.32),
    );

    // Teardrop GPS Location Pin hovering directly above the bus
    final r = w * 0.082;
    final tipY = pinCenter.dy + r * 1.78;
    final pinPath = Path()
      ..moveTo(pinCenter.dx, tipY)
      ..cubicTo(
        pinCenter.dx - r * 0.34,
        pinCenter.dy + r * 1.05,
        pinCenter.dx - r * 1.08,
        pinCenter.dy + r * 0.44,
        pinCenter.dx - r,
        pinCenter.dy - r * 0.06,
      )
      ..arcToPoint(
        Offset(pinCenter.dx + r, pinCenter.dy - r * 0.06),
        radius: Radius.circular(r),
        clockwise: true,
      )
      ..cubicTo(
        pinCenter.dx + r * 1.08,
        pinCenter.dy + r * 0.44,
        pinCenter.dx + r * 0.34,
        pinCenter.dy + r * 1.05,
        pinCenter.dx,
        tipY,
      )
      ..close();

    canvas.drawPath(
      pinPath,
      Paint()..color = CampusColors.spaceIndigo,
    );
    canvas.drawPath(
      pinPath,
      Paint()
        ..color = Colors.white
        ..style = PaintingStyle.stroke
        ..strokeWidth = (inkStroke.strokeWidth * 1.15).clamp(1.6, 2.5),
    );

    final innerCenter = Offset(pinCenter.dx, pinCenter.dy - r * 0.06);
    canvas.drawCircle(innerCenter, r * 0.58, whiteFill);
    canvas.drawCircle(
      innerCenter,
      r * 0.34,
      Paint()..color = CampusColors.amethyst,
    );

    // Crisp GPS target crosshair + center gold dot inside the location pin
    final crossPaint = Paint()
      ..color = Colors.white
      ..strokeWidth = 1.6
      ..strokeCap = StrokeCap.round;
    final cr = r * 0.22;
    canvas.drawLine(
      Offset(innerCenter.dx - cr, innerCenter.dy),
      Offset(innerCenter.dx + cr, innerCenter.dy),
      crossPaint,
    );
    canvas.drawLine(
      Offset(innerCenter.dx, innerCenter.dy - cr),
      Offset(innerCenter.dx, innerCenter.dy + cr),
      crossPaint,
    );
    canvas.drawCircle(
      innerCenter,
      r * 0.09,
      Paint()..color = CampusColors.pinGold,
    );
  }

  void _paintSignalArc({
    required Canvas canvas,
    required Offset start,
    required Offset end,
    required double t,
  }) {
    final control = Offset(
      (start.dx + end.dx) / 2 + 22,
      (start.dy + end.dy) / 2 - 8,
    );
    const dotCount = 5;
    for (var i = 0; i < dotCount; i++) {
      final frac = ((i / dotCount) + t * 1.6) % 1.0;
      final inv = 1.0 - frac;
      final x = inv * inv * start.dx +
          2 * inv * frac * control.dx +
          frac * frac * end.dx;
      final y = inv * inv * start.dy +
          2 * inv * frac * control.dy +
          frac * frac * end.dy;

      final alpha = math.sin(frac * math.pi).clamp(0.0, 1.0) * 0.92;
      canvas.drawCircle(
        Offset(x, y),
        2.6,
        Paint()..color = Colors.white.withValues(alpha: alpha),
      );
    }
  }

  void _paintStarburst({
    required Canvas canvas,
    required Offset center,
    required double outerRadius,
    required double innerRadius,
    required double rotation,
    required Color color,
  }) {
    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.rotate(rotation);

    const points = 8;
    final path = Path();
    for (var i = 0; i < points * 2; i++) {
      final isOuter = i.isEven;
      final r = isOuter
          ? (i % 4 == 0 ? outerRadius : outerRadius * 0.68)
          : innerRadius;
      final a = (i * math.pi) / points - math.pi / 2;
      final x = math.cos(a) * r;
      final y = math.sin(a) * r;
      if (i == 0) {
        path.moveTo(x, y);
      } else {
        path.lineTo(x, y);
      }
    }
    path.close();

    canvas.drawPath(path, Paint()..color = color);
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _UniversityBusGpsPainter oldDelegate) {
    return oldDelegate.t != t;
  }
}
