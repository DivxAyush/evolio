import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/config/app_config.dart';
import '../core/services/launch_navigation_service.dart';
import '../core/theme/app_theme.dart';
import '../shared/providers/auth_provider.dart';
import '../shared/providers/core_providers.dart';
import '../shared/providers/daily_provider.dart';
import '../shared/providers/run_provider.dart';
import 'app_router.dart';

class EvolioApp extends ConsumerStatefulWidget {
  const EvolioApp({super.key});

  @override
  ConsumerState<EvolioApp> createState() => _EvolioAppState();
}

class _EvolioAppState extends ConsumerState<EvolioApp>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      unawaited(
        ref.read(launchNavigationServiceProvider).initializeNativeListener(
              _handleLaunchTarget,
            ),
      );
      unawaited(
        ref.read(localNotificationServiceProvider).initialize(
          onTap: (payload) {
            _handleLaunchTarget(
              LaunchTarget.fromNotificationPayload(payload),
            );
          },
        ),
      );
    });
  }

  void _handleLaunchTarget(LaunchTarget? target) {
    if (!mounted || target == null) return;
    final auth = ref.read(authProvider);
    if (auth.status != AuthStatus.authenticated) {
      ref.read(launchNavigationServiceProvider).setPending(target);
      return;
    }

    if (target.type == LaunchTargetType.dailySummary) {
      unawaited(ref.read(todayTasksProvider.notifier).silentRefresh());
    }
    final router = ref.read(appRouterProvider);
    navigateToLaunchTarget(router, target);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      final auth = ref.read(authProvider);
      if (auth.status == AuthStatus.authenticated) {
        unawaited(ref.read(todayTasksProvider.notifier).silentRefresh());
        unawaited(ref.read(activeRunProvider.notifier).hydrateFromNative());
        unawaited(ref.read(runRepositoryProvider).syncPendingRuns());
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final themeMode = ref.watch(themeProvider);
    final router = ref.watch(appRouterProvider);

    return MaterialApp.router(
      title: AppConfig.appName,
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      darkTheme: AppTheme.darkTheme,
      themeMode: themeMode,
      themeAnimationDuration: const Duration(milliseconds: 220),
      routerConfig: router,
    );
  }
}
