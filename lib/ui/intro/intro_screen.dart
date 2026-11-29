import 'dart:async';

import 'package:flutter/material.dart';

import '../../data/models.dart';
import '../theme/campus_theme.dart';
import 'widgets/pastel_wave_backdrop.dart';

/// Branded launch splash screen (`lib/ui/intro/intro_screen.dart`).
///
/// Fully responsive in both portrait and landscape modes (scrollable with zero overflow).
class IntroScreen extends StatefulWidget {
  const IntroScreen({
    super.key,
    required this.onFinished,
  });

  final VoidCallback onFinished;

  @override
  State<IntroScreen> createState() => _IntroScreenState();
}

class _IntroScreenState extends State<IntroScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  Timer? _fallbackTimer;
  Timer? _reducedMotionTimer;
  bool _completed = false;
  bool _started = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 3200),
    );
    _controller.addStatusListener((status) {
      if (status == AnimationStatus.completed) {
        _finish();
      }
    });
    _fallbackTimer = Timer(const Duration(seconds: 6), _finish);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;

    if (MediaQuery.disableAnimationsOf(context)) {
      _controller.value = 0.80;
      _reducedMotionTimer = Timer(const Duration(milliseconds: 900), _finish);
    } else {
      _controller.forward();
    }
  }

  void _finish() {
    if (_completed || !mounted) return;
    _completed = true;
    _fallbackTimer?.cancel();
    _reducedMotionTimer?.cancel();
    widget.onFinished();
  }

  @override
  void dispose() {
    _fallbackTimer?.cancel();
    _reducedMotionTimer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final logoScale = CurvedAnimation(
      parent: _controller,
      curve: const Interval(0.04, 0.36, curve: Curves.easeOutBack),
    );
    final logoFade = CurvedAnimation(
      parent: _controller,
      curve: const Interval(0.0, 0.24, curve: Curves.easeOut),
    );
    final subtitleReveal = CurvedAnimation(
      parent: _controller,
      curve: const Interval(0.32, 0.62, curve: CampusMotion.enterCurve),
    );
    final exitFade = CurvedAnimation(
      parent: _controller,
      curve: const Interval(0.84, 1.0, curve: Curves.easeInOut),
    );

    return Scaffold(
      backgroundColor: CampusColors.cottonRose,
      body: PastelWaveBackdrop(
        role: UserRole.user,
        waveHeightFraction: 0.52,
        child: SafeArea(
          child: LayoutBuilder(
            builder: (context, constraints) {
              final availH = constraints.maxHeight;
              final isLandscape = availH < 460;
              final logoHeight = (availH * (isLandscape ? 0.34 : 0.30))
                  .clamp(76.0, 260.0);

              return SingleChildScrollView(
                physics: const ClampingScrollPhysics(),
                padding: EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: isLandscape ? 4 : 8,
                ),
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    minHeight: (availH - (isLandscape ? 8 : 16))
                        .clamp(0.0, 2000.0),
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: <Widget>[
                      // Top-right Skip pill (>=48dp tap target)
                      Align(
                        alignment: Alignment.centerRight,
                        child: TextButton(
                          onPressed: _finish,
                          style: TextButton.styleFrom(
                            minimumSize: const Size(64, 48),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 10,
                            ),
                            backgroundColor:
                                Colors.white.withValues(alpha: 0.36),
                            foregroundColor: CampusColors.spaceIndigo,
                            shape: const StadiumBorder(),
                          ),
                          child: const Text(
                            'Skip',
                            style: TextStyle(
                              fontWeight: FontWeight.w600,
                              fontSize: 15,
                            ),
                          ),
                        ),
                      ),

                      // Center transparent Raasta logo + tagline
                      Padding(
                        padding: EdgeInsets.symmetric(
                          vertical: isLandscape ? 4 : 12,
                        ),
                        child: AnimatedBuilder(
                          animation: _controller,
                          builder: (context, _) {
                            final contentOpacity =
                                (1.0 - exitFade.value).clamp(0.0, 1.0);
                            return Opacity(
                              opacity: contentOpacity,
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: <Widget>[
                                  Opacity(
                                    opacity: logoFade.value.clamp(0.0, 1.0),
                                    child: Transform.scale(
                                      scale: (0.86 + 0.14 * logoScale.value)
                                          .clamp(0.75, 1.06),
                                      child: Image.asset(
                                        CampusLogoBadge.splashAssetPath,
                                        key: const Key('splash_raasta_logo'),
                                        height: logoHeight,
                                        fit: BoxFit.contain,
                                        filterQuality: FilterQuality.medium,
                                        semanticLabel:
                                            'Raasta Campus Navigator',
                                      ),
                                    ),
                                  ),
                                  SizedBox(height: isLandscape ? 8 : 16),
                                  Opacity(
                                    opacity:
                                        subtitleReveal.value.clamp(0.0, 1.0),
                                    child: Transform.translate(
                                      offset: Offset(
                                        0,
                                        10 * (1 - subtitleReveal.value),
                                      ),
                                      child: Column(
                                        children: <Widget>[
                                          Text(
                                            'Find your way around campus',
                                            textAlign: TextAlign.center,
                                            style: Theme.of(context)
                                                .textTheme
                                                .titleMedium,
                                          ),
                                          const SizedBox(height: 4),
                                          Text(
                                            'Campus Navigator · Smart Multi-University Guide',
                                            textAlign: TextAlign.center,
                                            style: Theme.of(context)
                                                .textTheme
                                                .bodySmall,
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            );
                          },
                        ),
                      ),

                      // Subtle 3-dot progress indicator
                      Padding(
                        padding: EdgeInsets.only(
                          bottom: isLandscape ? 6 : 20,
                        ),
                        child: AnimatedBuilder(
                          animation: _controller,
                          builder: (context, _) {
                            final activeIndex =
                                (_controller.value * 6).floor() % 3;
                            return Row(
                              mainAxisSize: MainAxisSize.min,
                              children: List<Widget>.generate(3, (i) {
                                final active = i == activeIndex;
                                return AnimatedContainer(
                                  duration: CampusMotion.stateChange,
                                  margin: const EdgeInsets.symmetric(
                                    horizontal: 4,
                                  ),
                                  width: active ? 20 : 8,
                                  height: 8,
                                  decoration: BoxDecoration(
                                    color: active
                                        ? CampusColors.amethyst
                                        : Colors.white.withValues(alpha: 0.72),
                                    borderRadius: BorderRadius.circular(999),
                                  ),
                                );
                              }),
                            );
                          },
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}
