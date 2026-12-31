import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/constants/app_constants.dart';
import '../../core/services/launch_navigation_service.dart';
import '../../core/theme/evolio_colors.dart';
import '../../shared/providers/auth_provider.dart';
import '../../shared/providers/core_providers.dart';
import '../../shared/widgets/app_buttons.dart';
import '../../shared/widgets/evolio_logo.dart';

double _intervalProgress(
  double t,
  double begin,
  double end, [
  Curve curve = Curves.linear,
]) {
  if (t <= begin) return 0.0;
  if (t >= end) return 1.0;
  final raw = ((t - begin) / (end - begin)).clamp(0.0, 1.0).toDouble();
  return curve.transform(raw);
}

class SplashScreen extends ConsumerStatefulWidget {
  const SplashScreen({super.key});

  @override
  ConsumerState<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends ConsumerState<SplashScreen>
    with TickerProviderStateMixin {
  late final AnimationController _introController;
  late final AnimationController _exitController;

  bool _started = false;
  bool _runningBootstrap = false;
  bool _bootstrapDone = false;
  bool _introDone = false;
  bool _navigating = false;
  bool _reduceMotion = false;
  String? _error;

  static const Duration _introDuration = Duration(milliseconds: 2200);
  static const Duration _exitDuration = Duration(milliseconds: 240);

  @override
  void initState() {
    super.initState();
    _introController = AnimationController(
      vsync: this,
      duration: _introDuration,
    );
    _exitController = AnimationController(
      vsync: this,
      duration: _exitDuration,
    );

    _introController.addStatusListener((status) {
      if (status == AnimationStatus.completed && mounted) {
        if (!_introDone) {
          setState(() => _introDone = true);
        }
        _maybeNavigate();
      }
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    _reduceMotion = MediaQuery.disableAnimationsOf(context);

    if (_reduceMotion) {
      _introController.value = 1.0;
      _introDone = true;
    } else {
      unawaited(_introController.forward());
    }

    WidgetsBinding.instance.addPostFrameCallback((_) => _initialize());
  }

  @override
  void dispose() {
    _introController.dispose();
    _exitController.dispose();
    super.dispose();
  }

  Future<void> _initialize() async {
    if (_runningBootstrap || _navigating) return;
    setState(() {
      _runningBootstrap = true;
      _bootstrapDone = false;
      _error = null;
    });

    try {
      await Future.wait([
        ref.read(localNotificationServiceProvider).initialize(),
        ref.read(authProvider.notifier).bootstrap(),
      ]);

      if (!mounted) return;
      final notifLaunch =
          ref.read(localNotificationServiceProvider).consumeInitialTapPayload();
      if (notifLaunch != null) {
        ref.read(launchNavigationServiceProvider).setPending(
              LaunchTarget.fromNotificationPayload(notifLaunch),
            );
      }

      final hasPendingDeepLink =
          ref.read(launchNavigationServiceProvider).hasPending;
      setState(() {
        _runningBootstrap = false;
        _bootstrapDone = true;
        if (hasPendingDeepLink) {
          _introController.value = 1.0;
          _introDone = true;
        }
      });
      _maybeNavigate();
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error = 'Unable to initialize Evolio. Please try again.';
        _runningBootstrap = false;
        _bootstrapDone = false;
        _introController.value = 1.0;
        _introDone = true;
      });
    }
  }

  void _handleSkipTap() {
    if (!_bootstrapDone || _error != null || _navigating) return;
    _introController.value = 1.0;
    if (!_introDone) {
      setState(() => _introDone = true);
    }
    _maybeNavigate();
  }

  Future<void> _maybeNavigate() async {
    if (!_bootstrapDone || !_introDone || _error != null || _navigating) {
      return;
    }
    _navigating = true;

    unawaited(HapticFeedback.lightImpact());
    if (!_reduceMotion) {
      try {
        await _exitController.forward();
      } catch (_) {}
    }
    if (!mounted) return;

    final authState = ref.read(authProvider);
    final pendingTarget =
        ref.read(launchNavigationServiceProvider).consumePending();
    if (authState.status == AuthStatus.authenticated) {
      if (pendingTarget != null) {
        navigateToLaunchTarget(GoRouter.of(context), pendingTarget);
      } else if (authState.user?.isAdmin == true) {
        context.go('/admin');
      } else {
        context.go('/home');
      }
    } else if (!authState.onboardingCompleted) {
      context.go('/onboarding');
    } else {
      context.go('/login');
    }
  }

  @override
  Widget build(BuildContext context) {
    final safePadding = MediaQuery.paddingOf(context);
    final overlayStyle = SystemUiOverlayStyle.light.copyWith(
      statusBarColor: Colors.transparent,
      systemNavigationBarColor: const Color(0xFF030403),
      systemNavigationBarIconBrightness: Brightness.light,
      statusBarIconBrightness: Brightness.light,
      statusBarBrightness: Brightness.dark,
    );

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: overlayStyle,
      child: Scaffold(
        backgroundColor: const Color(0xFF030403),
        resizeToAvoidBottomInset: false,
        body: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: _handleSkipTap,
          child: AnimatedBuilder(
            animation: _exitController,
            builder: (context, child) {
              final exitFade =
                  1.0 - Curves.easeInCubic.transform(_exitController.value);
              final exitScale = 1.0 + _exitController.value * 0.02;
              return Opacity(
                opacity: exitFade,
                child: Transform.scale(
                  scale: exitScale,
                  child: child,
                ),
              );
            },
            child: AnimatedBuilder(
              animation: _introController,
              builder: (context, _) {
                final t = _introController.value;

                // Ambient glow fades in as green wash settles.
                final glowOpacity =
                    _intervalProgress(t, 0.72, 0.94, Curves.easeOut);

                // Logo + slogan reveal after green screen wash lowers opacity.
                final lockupT =
                    _intervalProgress(t, 0.78, 0.92, Curves.easeOutCubic);
                final lockupScale = 0.88 + lockupT * 0.12;
                final sloganT =
                    _intervalProgress(t, 0.84, 0.98, Curves.easeOutCubic);
                final creditOpacity =
                    _intervalProgress(t, 0.86, 1.0, Curves.easeOut) * 0.54;

                return Stack(
                  fit: StackFit.expand,
                  children: [
                    // 1. Pitch black obsidian backdrop.
                    const DecoratedBox(
                      decoration: BoxDecoration(
                        color: Color(0xFF030403),
                      ),
                    ),

                    // 2. Ambient top/bottom lime edge glows after wash settles.
                    Opacity(
                      opacity: glowOpacity,
                      child: const Stack(
                        fit: StackFit.expand,
                        children: [
                          DecoratedBox(
                            decoration: BoxDecoration(
                              gradient: RadialGradient(
                                center: Alignment(0.0, -1.05),
                                radius: 1.38,
                                colors: [
                                  Color(0x46C5FA78),
                                  Color(0x1D8CC44A),
                                  Color(0x094A7020),
                                  Colors.transparent,
                                ],
                                stops: [0.0, 0.36, 0.68, 1.0],
                              ),
                            ),
                          ),
                          DecoratedBox(
                            decoration: BoxDecoration(
                              gradient: RadialGradient(
                                center: Alignment(0.0, 1.06),
                                radius: 1.32,
                                colors: [
                                  Color(0x38C5FA78),
                                  Color(0x188CC44A),
                                  Color(0x084A7020),
                                  Colors.transparent,
                                ],
                                stops: [0.0, 0.34, 0.66, 1.0],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),

                    // 3. Choreographed orange-ball drop -> 2 bounces -> curvy track ->
                    //    orange-to-green center expansion -> opacity fade out.
                    if (t < 0.92)
                      Positioned.fill(
                        child: CustomPaint(
                          painter: _SplashRunnerPainter(
                            progress: t,
                            topSafePadding: safePadding.top,
                          ),
                        ),
                      ),

                    // 4. Centered Brand Lockup + Slogan.
                    Center(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 28),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Opacity(
                              opacity: lockupT,
                              child: Transform.scale(
                                scale: lockupScale,
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  crossAxisAlignment: CrossAxisAlignment.center,
                                  children: [
                                    const EvolioLogo(
                                      size: 58,
                                      backgroundColor: Colors.transparent,
                                      strokeColor: EvolioColors.limeGreen,
                                      paddingFraction: 0.08,
                                    ),
                                    const SizedBox(width: 12),
                                    Text(
                                      AppConstants.brandWordmark,
                                      style: Theme.of(context)
                                          .textTheme
                                          .headlineMedium
                                          ?.copyWith(
                                            color: EvolioColors.offWhite,
                                            fontSize: 38,
                                            fontWeight: FontWeight.w800,
                                            letterSpacing: -0.9,
                                            height: 1.0,
                                          ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            const SizedBox(height: 16),
                            Opacity(
                              opacity: sloganT,
                              child: Transform.translate(
                                offset: Offset(0, (1.0 - sloganT) * 10),
                                child: Text(
                                  AppConstants.tagline,
                                  textAlign: TextAlign.center,
                                  style: Theme.of(context)
                                      .textTheme
                                      .bodyMedium
                                      ?.copyWith(
                                        color: EvolioColors.offWhite
                                            .withValues(alpha: 0.84),
                                        fontSize: 15.5,
                                        fontWeight: FontWeight.w500,
                                        letterSpacing: 0.25,
                                      ),
                                ),
                              ),
                            ),
                            if (_error != null) ...[
                              const SizedBox(height: 24),
                              Text(
                                _error!,
                                textAlign: TextAlign.center,
                                style: Theme.of(context)
                                    .textTheme
                                    .bodySmall
                                    ?.copyWith(
                                      color: EvolioColors.offWhite
                                          .withValues(alpha: 0.85),
                                    ),
                              ),
                              const SizedBox(height: 12),
                              SizedBox(
                                width: 164,
                                child: PrimaryButton(
                                  label: 'Retry',
                                  onPressed: _initialize,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),

                    // 5. Bottom developer credit.
                    Positioned(
                      left: 24,
                      right: 24,
                      bottom: safePadding.bottom + 20,
                      child: Opacity(
                        opacity: creditOpacity,
                        child: Text(
                          AppConstants.developerCredit,
                          textAlign: TextAlign.center,
                          style:
                              Theme.of(context).textTheme.labelMedium?.copyWith(
                                    color: EvolioColors.offWhite,
                                    letterSpacing: 0.8,
                                  ),
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

class _SplashRunnerPainter extends CustomPainter {
  const _SplashRunnerPainter({
    required this.progress,
    required this.topSafePadding,
  });

  final double progress;
  final double topSafePadding;

  static const Color _orangeCore = Color(0xFFFF6B1A);
  static const Color _orangeBright = Color(0xFFFFA24C);
  static const Color _midGold = Color(0xFFE7DF2B);
  static const Color _limeCore = EvolioColors.limeGreen;

  double _trackWaveY(double x, double centerY, double width, double phase) {
    final norm = (x / width) * math.pi * 2.4 + phase;
    return centerY + math.sin(norm) * 26.0 + math.cos(norm * 0.55) * 11.0;
  }

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final cx = w * 0.5;
    final cy = h * 0.5;

    // Punch-hole origin right near top center bezel/cutout.
    final punchY = topSafePadding > 0 ? math.max(14.0, topSafePadding * 0.44) : 18.0;

    // Phase timeline:
    // 0.00..0.09 : Drop from punch-hole to center
    // 0.09..0.17 : Bounce 1 (parabolic arc up ~74dp & back to center)
    // 0.17..0.25 : Bounce 2 (parabolic arc up ~30dp & back to center)
    // 0.25..0.58 : Winding curvy track scrolls left beneath centered rolling ball
    // 0.58..0.77 : Ball expands from center to cover screen, orange -> lime green
    // 0.74..0.89 : Green wash fades down smoothly in opacity
    double ballY = cy;
    double scaleX = 1.0;
    double scaleY = 1.0;
    double ballRadius = 11.5;
    Color ballColor = _orangeCore;
    double ballOpacity = 1.0;
    double trackOpacity = 0.0;
    double trackPhase = 0.0;
    double rollRotation = 0.0;

    if (progress < 0.09) {
      final p = _intervalProgress(progress, 0.0, 0.09, Curves.easeIn);
      ballY = punchY + (cy - punchY) * p;
      // Slight vertical stretch while falling.
      scaleX = 0.90 + 0.10 * (1.0 - p);
      scaleY = 1.16 - 0.16 * (1.0 - p);
      ballRadius = 7.5 + 4.0 * p;
    } else if (progress < 0.17) {
      final p = (progress - 0.09) / 0.08;
      final arc = math.sin(p * math.pi);
      ballY = cy - arc * 74.0;
      if (p < 0.14) {
        scaleX = 1.24;
        scaleY = 0.78;
      }
    } else if (progress < 0.25) {
      final p = (progress - 0.17) / 0.08;
      final arc = math.sin(p * math.pi);
      ballY = cy - arc * 30.0;
      if (p < 0.14) {
        scaleX = 1.16;
        scaleY = 0.85;
      }
    } else if (progress < 0.58) {
      final p = (progress - 0.25) / 0.33;
      trackPhase = p * math.pi * 4.4;
      rollRotation = p * math.pi * 6.5;
      trackOpacity = _intervalProgress(progress, 0.23, 0.31, Curves.easeOut) *
          (1.0 - _intervalProgress(progress, 0.53, 0.59, Curves.easeIn));
      // Ball stays horizontally centered while riding the winding track crest + slight forward roll lean.
      ballY = _trackWaveY(cx, cy, w, trackPhase) - ballRadius * 0.95;
      scaleX = 1.04;
      scaleY = 0.96;
    } else {
      trackPhase = math.pi * 4.4;
      final expandT = _intervalProgress(progress, 0.58, 0.77, Curves.easeInOutCubic);
      final maxR = math.sqrt(cx * cx + cy * cy) + 28.0;
      ballRadius = 11.5 + (maxR - 11.5) * expandT;

      // Smooth multi-stop morph from Orange -> Gold -> Evolio Lime Green.
      if (expandT < 0.45) {
        ballColor = Color.lerp(_orangeCore, _midGold, expandT / 0.45)!;
      } else {
        ballColor = Color.lerp(_midGold, _limeCore, (expandT - 0.45) / 0.55)!;
      }

      // Fade opacity down cleanly once green fills the screen.
      final fadeOut = _intervalProgress(progress, 0.74, 0.89, Curves.easeOutCubic);
      ballOpacity = 1.0 - fadeOut;
    }

    // Draw subtle punch-hole drop gleam when progress is early.
    if (progress < 0.14) {
      final gleamOpacity = 1.0 - _intervalProgress(progress, 0.04, 0.14);
      final gleamPaint = Paint()
        ..color = _orangeCore.withValues(alpha: 0.45 * gleamOpacity)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 10);
      canvas.drawCircle(Offset(cx, punchY), 9.0, gleamPaint);
    }

    // Draw bounce floor shadow during bounces.
    if (progress >= 0.06 && progress < 0.26) {
      final heightAbove = (cy - ballY).clamp(0.0, 90.0);
      final shadowAlpha = (0.34 - (heightAbove / 90.0) * 0.24).clamp(0.0, 0.34);
      final shadowWidth = 28.0 - (heightAbove / 90.0) * 14.0;
      final shadowPaint = Paint()
        ..color = _orangeCore.withValues(alpha: shadowAlpha)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8);
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset(cx, cy + ballRadius + 4),
          width: shadowWidth,
          height: 6,
        ),
        shadowPaint,
      );
    }

    // Draw curvy winding running track ("teda meda track") moving left behind the ball.
    if (trackOpacity > 0.005) {
      _paintCurvyTrack(canvas, size, cy, trackPhase, trackOpacity);

      // Forward-to-right speed streaks behind centered ball.
      final streakPaint = Paint()
        ..strokeCap = StrokeCap.round
        ..strokeWidth = 2.4;
      for (var i = 0; i < 3; i++) {
        final dy = (i - 1) * 7.0;
        final len = 26.0 - i * 5.0;
        streakPaint.color =
            _orangeBright.withValues(alpha: trackOpacity * (0.65 - i * 0.16));
        canvas.drawLine(
          Offset(cx - ballRadius - 6 - i * 4, ballY + dy),
          Offset(cx - ballRadius - 6 - i * 4 - len, ballY + dy + 2),
          streakPaint,
        );
      }
    }

    if (ballOpacity <= 0.005) return;

    // During expansion, draw solid radial morphing circle filling screen smoothly.
    if (progress >= 0.58) {
      final fillPaint = Paint()
        ..color = ballColor.withValues(alpha: ballOpacity);
      canvas.drawCircle(Offset(cx, ballY), ballRadius, fillPaint);
      return;
    }

    // Glowing aura around rolling/bouncing orange ball.
    final auraPaint = Paint()
      ..color = _orangeCore.withValues(alpha: 0.36 * ballOpacity)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 14);
    canvas.drawCircle(Offset(cx, ballY), ballRadius * 1.45, auraPaint);

    // Core ball with directional highlight + rolling stitch cue.
    canvas.save();
    canvas.translate(cx, ballY);
    canvas.scale(scaleX, scaleY);

    final spherePaint = Paint()
      ..shader = RadialGradient(
        center: const Alignment(-0.32, -0.35),
        radius: 0.95,
        colors: [
          _orangeBright.withValues(alpha: ballOpacity),
          _orangeCore.withValues(alpha: ballOpacity),
          const Color(0xFFD94A08).withValues(alpha: ballOpacity),
        ],
      ).createShader(Rect.fromCircle(center: Offset.zero, radius: ballRadius));
    canvas.drawCircle(Offset.zero, ballRadius, spherePaint);

    // Subtle rolling highlight dot showing forward spin toward the right.
    if (progress >= 0.25 && progress < 0.58) {
      final spinAngle = rollRotation;
      final markerOffset = Offset(
        math.cos(spinAngle) * ballRadius * 0.48,
        math.sin(spinAngle) * ballRadius * 0.48,
      );
      canvas.drawCircle(
        markerOffset,
        2.1,
        Paint()..color = Colors.white.withValues(alpha: 0.55 * ballOpacity),
      );
    }

    canvas.restore();
  }

  void _paintCurvyTrack(
    Canvas canvas,
    Size size,
    double centerY,
    double phase,
    double opacity,
  ) {
    final w = size.width;
    const step = 8.0;

    // Outer ambient track ribbon + running lanes.
    final ribbonPath = Path();
    final topEdge = Path();
    final bottomEdge = Path();

    for (double x = -12; x <= w + 12; x += step) {
      final y = _trackWaveY(x, centerY, w, phase);
      if (x == -12) {
        ribbonPath.moveTo(x, y);
        topEdge.moveTo(x, y - 16);
        bottomEdge.moveTo(x, y + 16);
      } else {
        ribbonPath.lineTo(x, y);
        topEdge.lineTo(x, y - 16);
        bottomEdge.lineTo(x, y + 16);
      }
    }

    // Broad warm dark running-track band.
    canvas.drawPath(
      ribbonPath,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 34
        ..strokeCap = StrokeCap.round
        ..color = const Color(0xFF1E130B).withValues(alpha: 0.88 * opacity),
    );

    // Glowing side lane rails.
    final railPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6
      ..color = _orangeCore.withValues(alpha: 0.48 * opacity);
    canvas.drawPath(topEdge, railPaint);
    canvas.drawPath(bottomEdge, railPaint);

    // Scrolling dashed center runner line for track movement sense.
    final dashPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0
      ..strokeCap = StrokeCap.round
      ..color = _orangeBright.withValues(alpha: 0.52 * opacity);

    final dashSpacing = 26.0;
    final dashScrollOffset = (phase / (math.pi * 2)) * 90.0;
    for (double baseX = -dashSpacing; baseX <= w + dashSpacing; baseX += dashSpacing) {
      final sx = baseX - (dashScrollOffset % dashSpacing);
      final ex = sx + 12.0;
      if (ex < 0 || sx > w) continue;
      final sy = _trackWaveY(sx, centerY, w, phase);
      final ey = _trackWaveY(ex, centerY, w, phase);
      canvas.drawLine(Offset(sx, sy), Offset(ex, ey), dashPaint);
    }
  }

  @override
  bool shouldRepaint(covariant _SplashRunnerPainter oldDelegate) {
    return oldDelegate.progress != progress ||
        oldDelegate.topSafePadding != topSafePadding;
  }
}
