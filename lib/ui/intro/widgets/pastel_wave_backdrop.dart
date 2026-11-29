import 'package:flutter/material.dart';

import '../../../data/models.dart';
import '../../theme/campus_theme.dart';

/// Ultra-smooth, GPU-friendly Cotton Rose -> Lilac -> Lavender Veil backdrop
/// with delicate white wave lines matching `campus_navigator_design_system.md`.
///
/// Optimized for zero jitter on mobile hardware:
/// - Static `CustomPaint` wave lines (`shouldRepaint => false`, zero per-frame CPU/GPU ticker overhead)
/// - Smooth `AnimatedContainer` gradient transition only when switching User/Admin role
class PastelWaveBackdrop extends StatelessWidget {
  const PastelWaveBackdrop({
    super.key,
    required this.role,
    this.waveHeightFraction = 0.42,
    this.child,
  });

  final UserRole role;
  final double waveHeightFraction;
  final Widget? child;

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final colors = CampusColors.headerGradientColors(role);

    return Stack(
      fit: StackFit.expand,
      children: <Widget>[
        AnimatedContainer(
          duration: reduceMotion
              ? Duration.zero
              : const Duration(milliseconds: 280),
          curve: CampusMotion.enterCurve,
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: colors,
              stops: const <double>[0.0, 0.50, 1.0],
            ),
          ),
        ),
        IgnorePointer(
          child: RepaintBoundary(
            child: CustomPaint(
              painter: _SmoothWaveLinesPainter(
                heightFraction: waveHeightFraction,
              ),
              size: Size.infinite,
            ),
          ),
        ),
        ?child,
      ],
    );
  }
}

class _SmoothWaveLinesPainter extends CustomPainter {
  const _SmoothWaveLinesPainter({
    required this.heightFraction,
  });

  final double heightFraction;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final bandH = size.height * heightFraction;

    final primaryStroke = Paint()
      ..color = Colors.white.withValues(alpha: 0.30)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4;

    final secondaryStroke = Paint()
      ..color = Colors.white.withValues(alpha: 0.18)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0;

    for (var i = 0; i < 4; i++) {
      final yBase = bandH * (0.20 + i * 0.21);
      final shift = (i.isEven ? 5.0 : -4.0) * (0.7 + i * 0.15);
      final path = Path()
        ..moveTo(-24, yBase + shift * 0.4)
        ..cubicTo(
          w * 0.26,
          yBase - 34 + shift,
          w * 0.64,
          yBase + 38 - shift,
          w + 24,
          yBase - 12 + shift * 0.5,
        );
      canvas.drawPath(path, i.isEven ? primaryStroke : secondaryStroke);
    }

    if (heightFraction >= 0.42) {
      final lowY1 = size.height * 0.76;
      final lowY2 = size.height * 0.82;
      final p1 = Path()
        ..moveTo(-24, lowY1 + 2.0)
        ..cubicTo(
          w * 0.30,
          lowY1 - 28,
          w * 0.68,
          lowY1 + 32,
          w + 24,
          lowY1 - 10,
        );
      final p2 = Path()
        ..moveTo(-24, lowY2 - 2.0)
        ..cubicTo(
          w * 0.32,
          lowY2 - 22,
          w * 0.70,
          lowY2 + 26,
          w + 24,
          lowY2 - 6,
        );
      canvas.drawPath(p1, primaryStroke);
      canvas.drawPath(p2, secondaryStroke);
    }
  }

  @override
  bool shouldRepaint(covariant _SmoothWaveLinesPainter oldDelegate) {
    return oldDelegate.heightFraction != heightFraction;
  }
}

/// Framed official Raasta / Campus Navigator icon badge for headers & shells.
class CampusLogoBadge extends StatelessWidget {
  const CampusLogoBadge({
    super.key,
    this.size = 84,
    this.borderRadius = 22,
  });

  static const String assetPath = 'assets/images/campus_navigator_logo.png';
  static const String splashAssetPath = 'assets/images/raasta_splash_logo.png';

  final double size;
  final double borderRadius;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(borderRadius),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: CampusColors.ambientShadow(0.16),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(borderRadius),
        child: Image.asset(
          assetPath,
          fit: BoxFit.contain,
          filterQuality: FilterQuality.medium,
          semanticLabel: 'Raasta Campus Navigator logo',
        ),
      ),
    );
  }
}
