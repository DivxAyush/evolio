import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/constants/app_constants.dart';
import '../../core/theme/evolio_colors.dart';
import '../../shared/providers/auth_provider.dart';
import '../../shared/providers/core_providers.dart';
import '../../shared/widgets/app_buttons.dart';
import '../../shared/widgets/evolio_logo.dart';

class SplashScreen extends ConsumerStatefulWidget {
  const SplashScreen({super.key});

  @override
  ConsumerState<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends ConsumerState<SplashScreen> {
  String? _error;
  bool _running = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _initialize());
  }

  Future<void> _initialize() async {
    if (_running) return;
    setState(() {
      _running = true;
      _error = null;
    });

    try {
      await ref.read(localNotificationServiceProvider).initialize();
      await ref.read(authProvider.notifier).bootstrap();

      if (!mounted) return;
      final authState = ref.read(authProvider);
      if (authState.status == AuthStatus.authenticated) {
        context.go('/home');
      } else if (!authState.onboardingCompleted) {
        context.go('/onboarding');
      } else {
        context.go('/login');
      }
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error = 'Unable to initialize Evolio. Please try again.';
        _running = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.of(context).disableAnimations;

    final logoWidget = Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const EvolioLogo(size: 72, backgroundColor: EvolioColors.charcoal),
        const SizedBox(height: 18),
        Text(
          AppConstants.brandWordmark,
          style: Theme.of(context).textTheme.displaySmall?.copyWith(
                color: EvolioColors.offWhite,
                fontWeight: FontWeight.w600,
                letterSpacing: -0.8,
              ),
        ),
        const SizedBox(height: 6),
        Text(
          AppConstants.tagline,
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: EvolioColors.offWhite.withValues(alpha: 0.7),
              ),
        ),
      ],
    );

    return Scaffold(
      backgroundColor: EvolioColors.matteBlack,
      body: SafeArea(
        child: SizedBox(
          width: double.infinity,
          height: double.infinity,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                const Spacer(),
                Center(
                  child: reduceMotion
                      ? logoWidget
                      : logoWidget
                          .animate()
                          .fadeIn(duration: 320.ms)
                          .scale(
                            begin: const Offset(0.92, 0.92),
                            end: const Offset(1, 1),
                            duration: 320.ms,
                            curve: Curves.easeOutCubic,
                          ),
                ),
                if (_error != null) ...[
                  const SizedBox(height: 28),
                  Text(
                    _error!,
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: EvolioColors.offWhite.withValues(alpha: 0.8),
                        ),
                  ),
                  const SizedBox(height: 14),
                  SizedBox(
                    width: 160,
                    child: PrimaryButton(
                      label: 'Retry',
                      onPressed: _initialize,
                    ),
                  ),
                ],
                const Spacer(),
                Text(
                  AppConstants.developerCredit,
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.labelMedium?.copyWith(
                        color: EvolioColors.offWhite.withValues(alpha: 0.55),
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
