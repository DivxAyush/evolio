import 'dart:async';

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
  late final AnimationController _pulseController;
  late final AnimationController _exitController;

  bool _started = false;
  bool _runningBootstrap = false;
  bool _bootstrapDone = false;
  bool _introDone = false;
  bool _navigating = false;
  bool _reduceMotion = false;
  String? _error;

  static const Duration _introDuration = Duration(milliseconds: 2100);
  static const Duration _pulseDuration = Duration(milliseconds: 1100);
  static const Duration _exitDuration = Duration(milliseconds: 240);

  @override
  void initState() {
    super.initState();
    _introController = AnimationController(
      vsync: this,
      duration: _introDuration,
    );
    _pulseController = AnimationController(
      vsync: this,
      duration: _pulseDuration,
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
      unawaited(_pulseController.repeat(reverse: true));
    }

    WidgetsBinding.instance.addPostFrameCallback((_) => _initialize());
  }

  @override
  void dispose() {
    _introController.dispose();
    _pulseController.dispose();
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
      systemNavigationBarColor: const Color(0xFF030403),
      systemNavigationBarIconBrightness: Brightness.light,
      statusBarIconBrightness: Brightness.light,
      statusBarBrightness: Brightness.dark,
    );
    final isWaiting = _introDone && !_bootstrapDone && _error == null;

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
            child: Stack(
              fit: StackFit.expand,
              children: [
                // 1. Deeper black backdrop with wider top & bottom green edge glows.
                const DecoratedBox(
                  decoration: BoxDecoration(
                    color: Color(0xFF030403),
                  ),
                ),
                const DecoratedBox(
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
                const DecoratedBox(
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

                // 2. Centered Brand Lockup + Typing Slogan.
                Center(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 28),
                    child: AnimatedBuilder(
                      animation: Listenable.merge([
                        _introController,
                        _pulseController,
                      ]),
                      builder: (context, _) {
                        final t = _introController.value;
                        final lockupT =
                            _intervalProgress(t, 0.0, 0.28, Curves.easeOutCubic);
                        final lockupScale = 0.94 + lockupT * 0.06;

                        final typingT =
                            _intervalProgress(t, 0.24, 0.86, Curves.linear);
                        const slogan = AppConstants.tagline;
                        final charCount = (typingT * slogan.length).round();
                        final visibleSlogan = slogan.substring(
                          0,
                          charCount.clamp(0, slogan.length),
                        );
                        final showCursor =
                            !_reduceMotion && t >= 0.22 && t < 0.95;
                        final cursorOpacity = showCursor
                            ? (0.3 + _pulseController.value * 0.7)
                            : 0.0;

                        return Column(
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
                            const SizedBox(height: 18),
                            SizedBox(
                              height: 26,
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Text(
                                    visibleSlogan,
                                    style: Theme.of(context)
                                        .textTheme
                                        .bodyMedium
                                        ?.copyWith(
                                          color: EvolioColors.offWhite
                                              .withValues(alpha: 0.80),
                                          fontSize: 15.5,
                                          fontWeight: FontWeight.w500,
                                          letterSpacing: 0.25,
                                        ),
                                  ),
                                  if (showCursor)
                                    Opacity(
                                      opacity: cursorOpacity,
                                      child: Container(
                                        width: 1.8,
                                        height: 16,
                                        margin: const EdgeInsets.only(left: 2),
                                        color: EvolioColors.limeGreen,
                                      ),
                                    ),
                                ],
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
                        );
                      },
                    ),
                  ),
                ),

                // 3. Bottom credit & optional cold-start waiting status.
                Positioned(
                  left: 24,
                  right: 24,
                  bottom: safePadding.bottom + 20,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (isWaiting) ...[
                        AnimatedBuilder(
                          animation: _pulseController,
                          builder: (context, _) {
                            final opacity =
                                0.48 + _pulseController.value * 0.42;
                            return Opacity(
                              opacity: opacity,
                              child: Text(
                                'Preparing your routine...',
                                style: Theme.of(context)
                                    .textTheme
                                    .labelSmall
                                    ?.copyWith(
                                      color: EvolioColors.limeGreen,
                                      letterSpacing: 0.3,
                                    ),
                              ),
                            );
                          },
                        ),
                        const SizedBox(height: 10),
                      ],
                      AnimatedBuilder(
                        animation: _introController,
                        builder: (context, child) {
                          final creditOpacity = _intervalProgress(
                            _introController.value,
                            0.65,
                            0.95,
                            Curves.easeOut,
                          );
                          return Opacity(
                            opacity: creditOpacity * 0.52,
                            child: child,
                          );
                        },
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
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
