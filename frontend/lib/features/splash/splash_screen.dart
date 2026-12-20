import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../core/constants/app_constants.dart';
import '../../core/services/launch_navigation_service.dart';
import '../../core/theme/evolio_colors.dart';
import '../../shared/providers/auth_provider.dart';
import '../../shared/providers/core_providers.dart';
import '../../shared/widgets/app_buttons.dart';
import 'splash_story_painter.dart';

double _progressInterval(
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
  late final AnimationController _storyController;
  late final AnimationController _ambientController;
  late final AnimationController _exitController;
  late final Listenable _canvasListenable;

  bool _started = false;
  bool _runningBootstrap = false;
  bool _bootstrapDone = false;
  bool _storyDone = false;
  bool _navigating = false;
  bool _reduceMotion = false;
  String? _error;

  static const Duration _storyDuration = Duration(milliseconds: 4200);
  static const Duration _ambientDuration = Duration(milliseconds: 3600);
  static const Duration _exitDuration = Duration(milliseconds: 280);

  @override
  void initState() {
    super.initState();
    _storyController = AnimationController(vsync: this, duration: _storyDuration);
    _ambientController = AnimationController(
      vsync: this,
      duration: _ambientDuration,
    );
    _exitController = AnimationController(vsync: this, duration: _exitDuration);
    _canvasListenable = Listenable.merge([
      _storyController,
      _ambientController,
    ]);

    _storyController.addStatusListener((status) {
      if (status == AnimationStatus.completed && mounted) {
        if (!_storyDone) {
          setState(() => _storyDone = true);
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
      _storyController.value = 1.0;
      _storyDone = true;
    } else {
      unawaited(_storyController.forward());
      unawaited(_ambientController.repeat());
    }

    WidgetsBinding.instance.addPostFrameCallback((_) => _initialize());
  }

  @override
  void dispose() {
    _storyController.dispose();
    _ambientController.dispose();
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
      await ref.read(localNotificationServiceProvider).initialize();
      await ref.read(authProvider.notifier).bootstrap();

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
          _storyController.value = 1.0;
          _storyDone = true;
        }
      });
      _maybeNavigate();
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error = 'Unable to initialize Evolio. Please try again.';
        _runningBootstrap = false;
        _bootstrapDone = false;
        // Ensure final brand lockup is visible behind the retry controls.
        _storyController.value = 1.0;
        _storyDone = true;
      });
    }
  }

  void _handleSkipTap() {
    if (!_bootstrapDone || _error != null || _navigating) return;
    _storyController.value = 1.0;
    if (!_storyDone) {
      setState(() => _storyDone = true);
    }
    _maybeNavigate();
  }

  Future<void> _maybeNavigate() async {
    if (!_bootstrapDone || !_storyDone || _error != null || _navigating) {
      return;
    }
    _navigating = true;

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
      systemNavigationBarColor: const Color(0xFF101010),
      systemNavigationBarIconBrightness: Brightness.light,
      statusBarIconBrightness: Brightness.light,
      statusBarBrightness: Brightness.dark,
    );

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: overlayStyle,
      child: Scaffold(
        backgroundColor: const Color(0xFF0E1012),
        resizeToAvoidBottomInset: false,
        body: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: _handleSkipTap,
          child: LayoutBuilder(
            builder: (context, constraints) {
              final width = constraints.maxWidth;
              final height = constraints.maxHeight;
              final shortest = width < height ? width : height;
              final isCompactHeight = height < 620;

              final heroMarkSize =
                  (shortest * (isCompactHeight ? 0.21 : 0.24)).clamp(74.0, 106.0).toDouble();
              final heroCenterY = height * (isCompactHeight ? 0.34 : 0.40);
              final lockupTop = heroCenterY + heroMarkSize * 0.5 + (isCompactHeight ? 18.0 : 28.0);
              final isWaiting = _storyDone && !_bootstrapDone && _error == null;

              return AnimatedBuilder(
                animation: _exitController,
                builder: (context, child) {
                  final exitFade =
                      1.0 - Curves.easeInCubic.transform(_exitController.value);
                  final exitScale = 1.0 + _exitController.value * 0.03;
                  return Opacity(
                    opacity: exitFade,
                    child: Transform.scale(
                      scale: exitScale,
                      child: child,
                    ),
                  );
                },
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    // 1. Full-screen procedural vector canvas (story + ambient).
                    RepaintBoundary(
                      child: AnimatedBuilder(
                        animation: _canvasListenable,
                        builder: (context, _) {
                          return CustomPaint(
                            size: Size(width, height),
                            painter: SplashStoryPainter(
                              progress: _storyController.value,
                              ambient: _ambientController.value,
                              heroCenterY: heroCenterY,
                              heroMarkSize: heroMarkSize,
                              isWaiting: isWaiting,
                              safePadding: safePadding,
                            ),
                          );
                        },
                      ),
                    ),

                    // 2. Story-only text overlays (zero rebuilds once story completes).
                    RepaintBoundary(
                      child: AnimatedBuilder(
                        animation: _storyController,
                        builder: (context, _) {
                          final t = _storyController.value;
                          return Stack(
                            fit: StackFit.expand,
                            children: [
                              if (t < 0.68 && _error == null)
                                Positioned(
                                  left: 24,
                                  right: 24,
                                  bottom: safePadding.bottom +
                                      (isCompactHeight ? 52.0 : 88.0),
                                  child: IgnorePointer(
                                    child: _StoryBeatIndicator(progress: t),
                                  ),
                                ),
                              Positioned(
                                top: lockupTop,
                                left: 24,
                                right: 24,
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    _AnimatedBrandWordmark(
                                      progress: t,
                                      isCompact: isCompactHeight,
                                    ),
                                    SizedBox(height: isCompactHeight ? 10 : 14),
                                    _ExpandingAccentDivider(progress: t),
                                    SizedBox(height: isCompactHeight ? 10 : 14),
                                    _TaglineReveal(
                                      progress: t,
                                      isCompact: isCompactHeight,
                                    ),
                                    SizedBox(height: isCompactHeight ? 14 : 20),
                                    _PillarChipRow(progress: t),
                                    if (_error != null) ...[
                                      SizedBox(height: isCompactHeight ? 16 : 24),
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
                              Positioned(
                                left: 24,
                                right: 24,
                                bottom: safePadding.bottom +
                                    (isCompactHeight ? 14.0 : 22.0),
                                child: Opacity(
                                  opacity: _progressInterval(
                                      t, 0.72, 0.94, Curves.easeOut),
                                  child: Text(
                                    AppConstants.developerCredit,
                                    textAlign: TextAlign.center,
                                    style: Theme.of(context)
                                        .textTheme
                                        .labelMedium
                                        ?.copyWith(
                                          color: EvolioColors.offWhite
                                              .withValues(alpha: 0.56),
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

                    // 3. Ambient waiting indicator (mounted only during slow cold starts).
                    if (isWaiting)
                      Positioned(
                        left: 24,
                        right: 24,
                        bottom:
                            safePadding.bottom + (isCompactHeight ? 42.0 : 52.0),
                        child: Center(
                          child: AnimatedBuilder(
                            animation: _ambientController,
                            builder: (context, _) {
                              return _WaitingPulseLabel(
                                ambient: _ambientController.value,
                              );
                            },
                          ),
                        ),
                      ),
                  ],
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

class _StoryBeatIndicator extends StatelessWidget {
  const _StoryBeatIndicator({required this.progress});

  final double progress;

  @override
  Widget build(BuildContext context) {
    final beats = [
      (
        label: 'PLAN',
        icon: LucideIcons.target,
        color: const Color(0xFF2FD4A4),
        start: 0.06,
        end: 0.27,
      ),
      (
        label: 'FOLLOW',
        icon: LucideIcons.circleCheck,
        color: const Color(0xFF47E187),
        start: 0.24,
        end: 0.46,
      ),
      (
        label: 'ACHIEVE',
        icon: LucideIcons.trophy,
        color: EvolioColors.limeGreen,
        start: 0.43,
        end: 0.64,
      ),
    ];

    return Stack(
      alignment: Alignment.center,
      children: [
        for (final beat in beats)
          Builder(
            builder: (context) {
              if (progress < beat.start || progress > beat.end) {
                return const SizedBox.shrink();
              }
              final localT =
                  ((progress - beat.start) / (beat.end - beat.start))
                      .clamp(0.0, 1.0)
                      .toDouble();
              final fadeIn =
                  _progressInterval(localT, 0.0, 0.30, Curves.easeOutCubic);
              final fadeOut =
                  1.0 - _progressInterval(localT, 0.70, 1.0, Curves.easeInCubic);
              final opacity = (fadeIn * fadeOut).clamp(0.0, 1.0).toDouble();
              final dy =
                  (1.0 - fadeIn) * 10.0 - _progressInterval(localT, 0.70, 1.0) * 8.0;

              return Opacity(
                opacity: opacity,
                child: Transform.translate(
                  offset: Offset(0, dy),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
                    decoration: BoxDecoration(
                      color: const Color(0xFF101814).withValues(alpha: 0.68),
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(
                        color: beat.color.withValues(alpha: 0.38),
                        width: 1,
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(beat.icon, size: 13, color: beat.color),
                        const SizedBox(width: 7),
                        Text(
                          beat.label,
                          style: Theme.of(context).textTheme.labelMedium?.copyWith(
                                color: beat.color,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 2.2,
                                fontSize: 11.5,
                              ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
      ],
    );
  }
}

class _AnimatedBrandWordmark extends StatelessWidget {
  const _AnimatedBrandWordmark({
    required this.progress,
    required this.isCompact,
  });

  final double progress;
  final bool isCompact;

  @override
  Widget build(BuildContext context) {
    const letters = ['e', 'v', 'o', 'l', 'i', 'o'];
    final fontSize = isCompact ? 34.0 : 42.0;

    final trackT = _progressInterval(progress, 0.72, 0.92, Curves.easeOutCubic);
    final letterGap = (1.0 - trackT) * 5.0;

    final dotT = _progressInterval(progress, 0.84, 0.96, Curves.easeOutBack);
    final dotOpacity = _progressInterval(progress, 0.84, 0.92, Curves.easeOut);

    final baseStyle = Theme.of(context).textTheme.displaySmall?.copyWith(
          fontSize: fontSize,
          fontWeight: FontWeight.w700,
          letterSpacing: -1.1,
          height: 1.0,
          color: EvolioColors.offWhite,
        );

    return Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.baseline,
      textBaseline: TextBaseline.alphabetic,
      children: [
        for (int i = 0; i < letters.length; i++) ...[
          Builder(
            builder: (context) {
              final start = 0.72 + i * 0.022;
              final end = start + 0.13;
              final lt = _progressInterval(progress, start, end, Curves.easeOutCubic);
              return Padding(
                padding: EdgeInsets.only(right: i == letters.length - 1 ? 0 : letterGap),
                child: Opacity(
                  opacity: lt,
                  child: Transform.translate(
                    offset: Offset(0, (1.0 - lt) * 18.0),
                    child: Text(letters[i], style: baseStyle),
                  ),
                ),
              );
            },
          ),
        ],
        Opacity(
          opacity: dotOpacity,
          child: Transform.scale(
            alignment: const Alignment(0, 0.72),
            scale: dotT <= 0.001 ? 0.01 : dotT,
            child: Text(
              '.',
              style: baseStyle?.copyWith(
                color: EvolioColors.limeGreen,
                fontWeight: FontWeight.w800,
                shadows: [
                  Shadow(
                    color: EvolioColors.limeGreen.withValues(alpha: 0.65 * dotOpacity),
                    blurRadius: 16,
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _ExpandingAccentDivider extends StatelessWidget {
  const _ExpandingAccentDivider({required this.progress});

  final double progress;

  @override
  Widget build(BuildContext context) {
    final dt = _progressInterval(progress, 0.79, 0.94, Curves.easeOutCubic);
    if (dt <= 0.005) return const SizedBox(height: 1.5);

    return Container(
      width: 118.0 * dt,
      height: 1.5,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(999),
        gradient: LinearGradient(
          colors: [
            Colors.transparent,
            EvolioColors.limeGreen.withValues(alpha: 0.85 * dt),
            Colors.transparent,
          ],
        ),
      ),
    );
  }
}

class _TaglineReveal extends StatelessWidget {
  const _TaglineReveal({
    required this.progress,
    required this.isCompact,
  });

  final double progress;
  final bool isCompact;

  @override
  Widget build(BuildContext context) {
    final tt = _progressInterval(progress, 0.81, 0.96, Curves.easeOutCubic);
    return Opacity(
      opacity: tt,
      child: Transform.translate(
        offset: Offset(0, (1.0 - tt) * 12.0),
        child: Text(
          AppConstants.tagline,
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                fontSize: isCompact ? 14.0 : 15.5,
                fontWeight: FontWeight.w500,
                letterSpacing: 0.2,
                color: EvolioColors.offWhite.withValues(alpha: 0.80),
              ),
        ),
      ),
    );
  }
}

class _PillarChipRow extends StatelessWidget {
  const _PillarChipRow({required this.progress});

  final double progress;

  @override
  Widget build(BuildContext context) {
    final ct = _progressInterval(progress, 0.86, 0.99, Curves.easeOutCubic);
    if (ct <= 0.005) return const SizedBox(height: 28);

    final mutedColor = EvolioColors.offWhite.withValues(alpha: 0.72);
    final labelStyle = Theme.of(context).textTheme.labelSmall?.copyWith(
          color: mutedColor,
          fontWeight: FontWeight.w600,
          letterSpacing: 0.6,
          fontSize: 11,
        );

    return Opacity(
      opacity: ct,
      child: Transform.translate(
        offset: Offset(0, (1.0 - ct) * 10.0),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
          decoration: BoxDecoration(
            color: const Color(0xFF171E19).withValues(alpha: 0.75),
            borderRadius: BorderRadius.circular(999),
            border: Border.all(
              color: EvolioColors.limeGreen.withValues(alpha: 0.22),
              width: 1,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(LucideIcons.target, size: 12, color: Color(0xFF2FD4A4)),
              const SizedBox(width: 5),
              Text('Plan', style: labelStyle),
              _dotDivider(),
              const Icon(LucideIcons.circleCheck, size: 12, color: Color(0xFF47E187)),
              const SizedBox(width: 5),
              Text('Follow', style: labelStyle),
              _dotDivider(),
              const Icon(LucideIcons.trophy, size: 12, color: EvolioColors.limeGreen),
              const SizedBox(width: 5),
              Text('Achieve', style: labelStyle),
            ],
          ),
        ),
      ),
    );
  }

  Widget _dotDivider() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8),
      child: Container(
        width: 3,
        height: 3,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: EvolioColors.offWhite.withValues(alpha: 0.32),
        ),
      ),
    );
  }
}

class _WaitingPulseLabel extends StatelessWidget {
  const _WaitingPulseLabel({required this.ambient});

  final double ambient;

  @override
  Widget build(BuildContext context) {
    final pulse = 0.45 + 0.55 * (0.5 + 0.5 * (ambient < 0.5 ? ambient * 2 : (1.0 - ambient) * 2));
    return Opacity(
      opacity: pulse.clamp(0.45, 0.95).toDouble(),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 6,
            height: 6,
            decoration: const BoxDecoration(
              shape: BoxShape.circle,
              color: EvolioColors.limeGreen,
            ),
          ),
          const SizedBox(width: 8),
          Text(
            'Preparing your space...',
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  color: EvolioColors.offWhite.withValues(alpha: 0.72),
                  letterSpacing: 0.4,
                ),
          ),
        ],
      ),
    );
  }
}
