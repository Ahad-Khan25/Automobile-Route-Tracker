import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../theme/campus_theme.dart';

/// Vibrant, container-free Welcome screen hero animation:
/// A walking campus student wearing a stylish two-tone backpack, holding a
/// glowing smartphone with a live navigation route in hand, and a bold animated
/// location pin (matching the Raasta compass-pin motif) floating directly above
/// him — rendered with zero blur filters for silky 60/120 FPS motion.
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

class _CampusExplorerIllustrationState extends State<CampusExplorerIllustration>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 4400),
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
              painter: _StudentNavigatorPainter(t: _controller.value),
            );
          },
        ),
      ),
    );
  }
}

class _StudentNavigatorPainter extends CustomPainter {
  const _StudentNavigatorPainter({required this.t});

  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final angle = t * math.pi * 2;

    // Silky periodic motion signals
    final walkBob = math.sin(angle * 2) * (h * 0.011);
    final strideSwing = math.sin(angle) * (w * 0.022);
    final pinFloat = math.sin(angle) * (h * 0.024);
    final pulseWave = (t * 2.0) % 1.0;
    final ribbonSway = math.sin(angle + 0.6) * (w * 0.015);
    final starSpin = math.sin(angle * 0.5) * 0.28;

    final strokeW = (w * 0.0085).clamp(1.4, 2.2);
    final inkStroke = Paint()
      ..color = CampusColors.spaceIndigo
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeW
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final thinStroke = Paint()
      ..color = CampusColors.spaceIndigo.withValues(alpha: 0.68)
      ..style = PaintingStyle.stroke
      ..strokeWidth = (strokeW * 0.7).clamp(1.0, 1.5)
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final inkFill = Paint()..color = CampusColors.spaceIndigo;
    final whiteFill = Paint()..color = CampusColors.surfaceCard;

    // 1. Airy decorative floating aura rings & sparkles (no container box!)
    canvas.drawCircle(
      Offset(w * 0.50, h * 0.58),
      w * 0.39,
      Paint()..color = Colors.white.withValues(alpha: 0.20),
    );
    canvas.drawCircle(
      Offset(w * 0.50, h * 0.58),
      w * 0.31,
      Paint()
        ..color = Colors.white.withValues(alpha: 0.32)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2,
    );

    // Sweeping Amethyst-to-white curved campus pathway ribbon behind the student
    final pathRibbon = Path()
      ..moveTo(w * 0.14 + ribbonSway, h * 0.62)
      ..cubicTo(
        w * 0.10 + ribbonSway,
        h * 0.76,
        w * 0.29 - ribbonSway * 0.5,
        h * 0.75,
        w * 0.26,
        h * 0.88,
      );
    canvas.drawPath(
      pathRibbon,
      Paint()
        ..color = Colors.white.withValues(alpha: 0.62)
        ..style = PaintingStyle.stroke
        ..strokeWidth = w * 0.042
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawPath(
      pathRibbon,
      Paint()
        ..color = CampusColors.amethyst.withValues(alpha: 0.32)
        ..style = PaintingStyle.stroke
        ..strokeWidth = w * 0.014
        ..strokeCap = StrokeCap.round,
    );

    // Floating crisp white 8-point compass starburst (right) & small sparkle (left)
    _paintStarburst(
      canvas: canvas,
      center: Offset(w * 0.83, h * 0.44 - walkBob * 0.8),
      outerRadius: w * 0.078,
      innerRadius: w * 0.024,
      rotation: starSpin,
      color: Colors.white.withValues(alpha: 0.94),
    );
    _paintStarburst(
      canvas: canvas,
      center: Offset(w * 0.20, h * 0.34 + pinFloat * 0.5),
      outerRadius: w * 0.045,
      innerRadius: w * 0.014,
      rotation: -starSpin * 1.2,
      color: Colors.white.withValues(alpha: 0.82),
    );

    // Floating accent dot near upper right
    canvas.drawCircle(
      Offset(w * 0.76, h * 0.24 - pinFloat * 0.6),
      w * 0.022,
      Paint()..color = CampusColors.pinGold.withValues(alpha: 0.90),
    );

    // Soft layered ground shadow beneath sneakers
    final shadowScale = 1.0 - (walkBob / (h * 0.08));
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(w * 0.50, h * 0.952),
        width: w * 0.42 * shadowScale,
        height: h * 0.032,
      ),
      Paint()..color = CampusColors.spaceIndigo.withValues(alpha: 0.14),
    );
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(w * 0.50, h * 0.952),
        width: w * 0.26 * shadowScale,
        height: h * 0.018,
      ),
      Paint()..color = CampusColors.spaceIndigo.withValues(alpha: 0.12),
    );

    // 2. Bold Animated Location Pin Floating Directly Above the Student
    _paintLocationPinAboveStudent(
      canvas: canvas,
      w: w,
      pinCenter: Offset(w * 0.50, h * 0.138 + pinFloat),
      pulseWave: pulseWave,
      inkStroke: inkStroke,
      whiteFill: whiteFill,
    );

    // Animated curved GPS signal dots rising from mobile phone to location pin
    _paintSignalArc(
      canvas: canvas,
      start: Offset(w * 0.725, h * 0.455 + walkBob),
      end: Offset(w * 0.555, h * 0.215 + pinFloat),
      t: t,
    );

    // 3. Stylish Walking Student with Backpack & Mobile Phone in Hand
    canvas.save();
    canvas.translate(0, walkBob);

    // --- Two-Tone Campus Backpack (worn clearly on back) ---
    final bagHandle = Path()
      ..moveTo(w * 0.345, h * 0.398)
      ..quadraticBezierTo(w * 0.332, h * 0.360, w * 0.382, h * 0.376);
    canvas.drawPath(bagHandle, inkStroke);

    final bagBody = RRect.fromRectAndCorners(
      Rect.fromLTWH(w * 0.252, h * 0.396, w * 0.162, h * 0.224),
      topLeft: Radius.circular(w * 0.076),
      topRight: Radius.circular(w * 0.044),
      bottomLeft: Radius.circular(w * 0.060),
      bottomRight: Radius.circular(w * 0.046),
    );
    canvas.drawRRect(bagBody, Paint()..color = CampusColors.amethyst);
    canvas.drawRRect(bagBody, inkStroke);

    // Top flap highlight on backpack
    final bagTopFlap = Path()
      ..moveTo(w * 0.255, h * 0.465)
      ..quadraticBezierTo(w * 0.332, h * 0.486, w * 0.410, h * 0.458);
    canvas.drawPath(bagTopFlap, thinStroke);

    // Front zipped pocket on backpack
    final pocketRRect = RRect.fromRectAndRadius(
      Rect.fromLTWH(w * 0.270, h * 0.502, w * 0.106, h * 0.092),
      Radius.circular(w * 0.028),
    );
    canvas.drawRRect(
      pocketRRect,
      Paint()..color = CampusColors.lavenderVeil,
    );
    canvas.drawRRect(pocketRRect, thinStroke);
    canvas.drawLine(
      Offset(w * 0.282, h * 0.526),
      Offset(w * 0.364, h * 0.526),
      thinStroke,
    );
    // Warm golden zipper pull
    canvas.drawCircle(
      Offset(w * 0.296, h * 0.534),
      w * 0.012,
      Paint()..color = CampusColors.pinGold,
    );

    // --- Legs & Sneakers (confident campus stride) ---
    final backFootDx = -strideSwing * 0.90;
    final frontFootDx = strideSwing * 1.00;

    final backTrouserPaint = Paint()..color = const Color(0xFF3F3869);
    final frontTrouserPaint = Paint()..color = CampusColors.spaceIndigo;

    final backLeg = Path()
      ..moveTo(w * 0.425, h * 0.604)
      ..lineTo(w * 0.494, h * 0.604)
      ..lineTo(w * 0.440 + backFootDx, h * 0.896)
      ..lineTo(w * 0.366 + backFootDx, h * 0.882)
      ..close();
    canvas.drawPath(backLeg, backTrouserPaint);
    canvas.drawPath(backLeg, inkStroke);

    final frontLeg = Path()
      ..moveTo(w * 0.490, h * 0.604)
      ..lineTo(w * 0.562, h * 0.600)
      ..lineTo(w * 0.628 + frontFootDx, h * 0.882)
      ..lineTo(w * 0.548 + frontFootDx, h * 0.896)
      ..close();
    canvas.drawPath(frontLeg, frontTrouserPaint);
    canvas.drawPath(frontLeg, inkStroke);

    // Subtle light leg highlight crease
    canvas.drawLine(
      Offset(w * 0.528, h * 0.665),
      Offset(w * 0.584 + frontFootDx * 0.82, h * 0.835),
      Paint()
        ..color = Colors.white.withValues(alpha: 0.22)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4
        ..strokeCap = StrokeCap.round,
    );

    // Back sneaker (white upper + Amethyst heel/sole trim)
    final backShoe = Path()
      ..moveTo(w * 0.366 + backFootDx, h * 0.882)
      ..lineTo(w * 0.438 + backFootDx, h * 0.894)
      ..lineTo(w * 0.492 + backFootDx, h * 0.934)
      ..lineTo(w * 0.352 + backFootDx, h * 0.928)
      ..close();
    canvas.drawPath(backShoe, whiteFill);
    canvas.drawPath(backShoe, inkStroke);
    canvas.drawLine(
      Offset(w * 0.358 + backFootDx, h * 0.918),
      Offset(w * 0.484 + backFootDx, h * 0.924),
      Paint()
        ..color = CampusColors.amethyst
        ..strokeWidth = 2.4
        ..strokeCap = StrokeCap.round,
    );

    // Front sneaker
    final frontShoe = Path()
      ..moveTo(w * 0.548 + frontFootDx, h * 0.894)
      ..lineTo(w * 0.624 + frontFootDx, h * 0.882)
      ..lineTo(w * 0.692 + frontFootDx, h * 0.920)
      ..lineTo(w * 0.544 + frontFootDx, h * 0.934)
      ..close();
    canvas.drawPath(frontShoe, whiteFill);
    canvas.drawPath(frontShoe, inkStroke);
    canvas.drawLine(
      Offset(w * 0.550 + frontFootDx, h * 0.924),
      Offset(w * 0.684 + frontFootDx, h * 0.914),
      Paint()
        ..color = CampusColors.amethyst
        ..strokeWidth = 2.4
        ..strokeCap = StrokeCap.round,
    );

    // --- Stylish Campus Hoodie / Jacket ---
    final torso = Path()
      ..moveTo(w * 0.414, h * 0.402)
      ..quadraticBezierTo(w * 0.490, h * 0.382, w * 0.558, h * 0.408)
      ..quadraticBezierTo(w * 0.592, h * 0.468, w * 0.570, h * 0.610)
      ..lineTo(w * 0.418, h * 0.614)
      ..quadraticBezierTo(w * 0.394, h * 0.506, w * 0.414, h * 0.402)
      ..close();
    canvas.drawPath(torso, whiteFill);
    canvas.drawPath(torso, inkStroke);

    // Subtle lavender hem band on hoodie
    final hemRect = RRect.fromRectAndRadius(
      Rect.fromLTWH(w * 0.419, h * 0.585, w * 0.148, h * 0.025),
      Radius.circular(w * 0.012),
    );
    canvas.drawRRect(
      hemRect,
      Paint()..color = CampusColors.lavenderVeil,
    );
    canvas.drawRRect(hemRect, thinStroke);

    // Hoodie collar & front pocket accent
    final collar = Path()
      ..moveTo(w * 0.452, h * 0.400)
      ..quadraticBezierTo(w * 0.498, h * 0.440, w * 0.538, h * 0.404);
    canvas.drawPath(collar, inkStroke);

    // Backpack shoulder strap crossing clearly over shoulder & chest
    final strapPath = Path()
      ..moveTo(w * 0.422, h * 0.404)
      ..quadraticBezierTo(w * 0.472, h * 0.472, w * 0.436, h * 0.574)
      ..lineTo(w * 0.410, h * 0.566)
      ..quadraticBezierTo(w * 0.440, h * 0.476, w * 0.400, h * 0.414)
      ..close();
    canvas.drawPath(strapPath, Paint()..color = CampusColors.amethyst);
    canvas.drawPath(strapPath, thinStroke);

    // --- Head, Warm Face & Styled Student Hair ---
    // Neck
    final neckRect = Rect.fromLTWH(w * 0.478, h * 0.368, w * 0.036, h * 0.034);
    canvas.drawRect(neckRect, Paint()..color = const Color(0xFFFFE5D9));
    canvas.drawLine(
      Offset(w * 0.478, h * 0.372),
      Offset(w * 0.478, h * 0.400),
      inkStroke,
    );
    canvas.drawLine(
      Offset(w * 0.514, h * 0.372),
      Offset(w * 0.514, h * 0.400),
      inkStroke,
    );

    // Head oval
    final headRect = Rect.fromCenter(
      center: Offset(w * 0.502, h * 0.332),
      width: w * 0.094,
      height: w * 0.102,
    );
    canvas.drawOval(headRect, Paint()..color = const Color(0xFFFFE8DC));
    canvas.drawOval(headRect, inkStroke);

    // Modern swooped student hair
    final hair = Path()
      ..moveTo(w * 0.452, h * 0.334)
      ..cubicTo(
        w * 0.438,
        h * 0.288,
        w * 0.496,
        h * 0.264,
        w * 0.550,
        h * 0.292,
      )
      ..cubicTo(
        w * 0.568,
        h * 0.302,
        w * 0.560,
        h * 0.324,
        w * 0.538,
        h * 0.318,
      )
      ..cubicTo(
        w * 0.506,
        h * 0.308,
        w * 0.478,
        h * 0.314,
        w * 0.470,
        h * 0.346,
      )
      ..close();
    canvas.drawPath(hair, inkFill);

    // Friendly minimal face looking toward phone (eye + soft smile)
    canvas.drawCircle(Offset(w * 0.526, h * 0.334), w * 0.0075, inkFill);
    final smile = Path()
      ..moveTo(w * 0.516, h * 0.354)
      ..quadraticBezierTo(w * 0.529, h * 0.362, w * 0.538, h * 0.352);
    canvas.drawPath(smile, thinStroke);

    // --- Back Arm ---
    final backArm = Path()
      ..moveTo(w * 0.414, h * 0.436)
      ..quadraticBezierTo(w * 0.382, h * 0.512, w * 0.422, h * 0.586);
    canvas.drawPath(backArm, inkStroke);

    // --- Front Arm Raised Holding Mobile Phone ---
    final frontArm = Path()
      ..moveTo(w * 0.542, h * 0.432)
      ..lineTo(w * 0.600, h * 0.512)
      ..lineTo(w * 0.688, h * 0.498)
      ..lineTo(w * 0.688, h * 0.528)
      ..lineTo(w * 0.584, h * 0.548)
      ..lineTo(w * 0.518, h * 0.478);
    canvas.drawPath(frontArm, whiteFill);
    canvas.drawPath(frontArm, inkStroke);

    // Hand holding phone
    canvas.drawCircle(
      Offset(w * 0.698, h * 0.514),
      w * 0.022,
      Paint()..color = const Color(0xFFFFE8DC),
    );
    canvas.drawCircle(Offset(w * 0.698, h * 0.514), w * 0.022, inkStroke);

    // --- Sleek Smartphone in Hand with Live Campus Route ---
    canvas.save();
    canvas.translate(w * 0.720, h * 0.480);
    canvas.rotate(0.20);

    final phoneBody = RRect.fromRectAndRadius(
      Rect.fromCenter(
        center: Offset.zero,
        width: w * 0.076,
        height: h * 0.104,
      ),
      Radius.circular(w * 0.018),
    );
    canvas.drawRRect(phoneBody, inkFill);

    final screenRect = RRect.fromRectAndRadius(
      Rect.fromCenter(
        center: Offset.zero,
        width: w * 0.058,
        height: h * 0.084,
      ),
      Radius.circular(w * 0.012),
    );
    canvas.drawRRect(screenRect, whiteFill);

    // Tiny campus map blocks on screen
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(-w * 0.022, -h * 0.032, w * 0.018, h * 0.016),
        const Radius.circular(2),
      ),
      Paint()..color = CampusColors.lavenderVeil,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(w * 0.005, h * 0.012, w * 0.018, h * 0.018),
        const Radius.circular(2),
      ),
      Paint()..color = CampusColors.cottonRose.withValues(alpha: 0.75),
    );

    // Glowing Amethyst route polyline on phone screen
    final miniRoute = Path()
      ..moveTo(-w * 0.016, h * 0.026)
      ..quadraticBezierTo(w * 0.014, h * 0.005, -w * 0.002, -h * 0.020);
    canvas.drawPath(
      miniRoute,
      Paint()
        ..color = CampusColors.amethyst
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0
        ..strokeCap = StrokeCap.round,
    );

    // Pulsing destination dot on screen
    final dotScale = 0.85 + 0.25 * math.sin(angle * 2);
    canvas.drawCircle(
      Offset(-w * 0.002, -h * 0.020),
      w * 0.011 * dotScale,
      Paint()..color = CampusColors.pinGold,
    );

    canvas.restore();
    canvas.restore();
  }

  void _paintLocationPinAboveStudent({
    required Canvas canvas,
    required double w,
    required Offset pinCenter,
    required double pulseWave,
    required Paint inkStroke,
    required Paint whiteFill,
  }) {
    // Crisp expanding radar rings radiating behind the floating pin
    for (var i = 0; i < 2; i++) {
      final wave = (pulseWave + i * 0.5) % 1.0;
      final ringRadius = w * (0.075 + wave * 0.14);
      final ringAlpha = (1.0 - wave) * 0.62;
      canvas.drawCircle(
        pinCenter,
        ringRadius,
        Paint()
          ..color = Colors.white.withValues(alpha: ringAlpha.clamp(0.0, 0.62))
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.6,
      );
    }

    // Soft layered translucent white halo (zero blur)
    canvas.drawCircle(
      pinCenter,
      w * 0.115,
      Paint()..color = Colors.white.withValues(alpha: 0.30),
    );

    // Unmistakable Teardrop Location Pin echoing the Raasta compass-pin motif
    final r = w * 0.078;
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

    // Rich Amethyst-to-Space-Indigo pin body with crisp white center compass dot
    canvas.drawPath(
      pinPath,
      Paint()..color = CampusColors.spaceIndigo,
    );
    canvas.drawPath(
      pinPath,
      Paint()
        ..color = Colors.white
        ..style = PaintingStyle.stroke
        ..strokeWidth = (inkStroke.strokeWidth * 1.1).clamp(1.6, 2.4),
    );

    final innerCenter = Offset(pinCenter.dx, pinCenter.dy - r * 0.06);
    canvas.drawCircle(innerCenter, r * 0.56, whiteFill);
    canvas.drawCircle(
      innerCenter,
      r * 0.32,
      Paint()..color = CampusColors.amethyst,
    );

    // Tiny white compass diamond inside the pin center
    final d = r * 0.22;
    final diamond = Path()
      ..moveTo(innerCenter.dx + d * 0.8, innerCenter.dy - d * 0.8)
      ..lineTo(innerCenter.dx + d * 0.18, innerCenter.dy + d * 0.18)
      ..lineTo(innerCenter.dx - d * 0.8, innerCenter.dy + d * 0.8)
      ..lineTo(innerCenter.dx - d * 0.18, innerCenter.dy - d * 0.18)
      ..close();
    canvas.drawPath(diamond, whiteFill);
  }

  void _paintSignalArc({
    required Canvas canvas,
    required Offset start,
    required Offset end,
    required double t,
  }) {
    final control = Offset(
      (start.dx + end.dx) / 2 + 28,
      (start.dy + end.dy) / 2 - 12,
    );
    const dotCount = 6;
    for (var i = 0; i < dotCount; i++) {
      final frac = ((i / dotCount) + t * 1.5) % 1.0;
      final inv = 1.0 - frac;
      final x = inv * inv * start.dx +
          2 * inv * frac * control.dx +
          frac * frac * end.dx;
      final y = inv * inv * start.dy +
          2 * inv * frac * control.dy +
          frac * frac * end.dy;

      final alpha = math.sin(frac * math.pi).clamp(0.0, 1.0) * 0.90;
      canvas.drawCircle(
        Offset(x, y),
        2.5,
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
  bool shouldRepaint(covariant _StudentNavigatorPainter oldDelegate) {
    return oldDelegate.t != t;
  }
}
