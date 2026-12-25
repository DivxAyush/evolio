import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../core/config/app_config.dart';
import '../core/services/connectivity_service.dart';
import '../core/services/launch_navigation_service.dart';
import '../core/theme/app_theme.dart';
import '../shared/providers/achievements_provider.dart';
import '../shared/providers/auth_provider.dart';
import '../shared/providers/core_providers.dart';
import '../shared/providers/daily_provider.dart';
import '../shared/providers/membership_provider.dart';
import '../shared/providers/nutrition_provider.dart';
import '../shared/providers/plans_provider.dart';
import '../evopace/evopace_provider.dart';
import '../shared/providers/pro_unlock_provider.dart';
import '../shared/widgets/evolio_toast.dart';
import '../shared/widgets/pro_welcome_modal.dart';
import 'app_router.dart';

class EvolioApp extends ConsumerStatefulWidget {
  const EvolioApp({super.key});

  @override
  ConsumerState<EvolioApp> createState() => _EvolioAppState();
}

class _EvolioAppState extends ConsumerState<EvolioApp>
    with WidgetsBindingObserver {
  Timer? _proSyncTimer;
  Duration? _currentPollInterval;
  bool _proSyncInFlight = false;
  DateTime? _lastResumeSyncAt;
  bool _welcomeDialogOpen = false;
  GoRouter? _listeningRouter;
  VoidCallback? _routerListener;
  bool _shownInitialOfflineToast = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      ref.read(connectivityProvider);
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
      _reconfigureProPolling();
      _maybeShowProWelcome();
      _maybeShowInitialOfflineToast();
    });
  }

  String _currentRoutePath() {
    final router = _listeningRouter;
    if (router != null) {
      return router.routerDelegate.currentConfiguration.uri.path;
    }
    return ref.read(appRouterProvider).routerDelegate.currentConfiguration.uri.path;
  }

  bool _isSplashRoute(String loc) =>
      loc.isEmpty || loc == '/' || loc == '/splash';

  void _maybeShowInitialOfflineToast() {
    if (!mounted || _shownInitialOfflineToast) return;
    final conn = ref.read(connectivityProvider);
    if (!conn.hasInitialized || conn.isOnline) return;
    if (_isSplashRoute(_currentRoutePath())) return;
    final navCtx = rootNavigatorKey.currentContext;
    if (navCtx == null || !navCtx.mounted) return;
    _shownInitialOfflineToast = true;
    EvolioToast.error(navCtx, 'No internet connection');
  }

  void _onConnectivityTransition(ConnectivityState? prev, ConnectivityState next) {
    if (!mounted) return;
    final loc = _currentRoutePath();
    final navCtx = rootNavigatorKey.currentContext;

    if (!next.isOnline) {
      if (prev != null && prev.isOnline) {
        if (!_isSplashRoute(loc) && navCtx != null && navCtx.mounted) {
          _shownInitialOfflineToast = true;
          EvolioToast.error(navCtx, 'No internet connection');
        } else {
          _shownInitialOfflineToast = false;
        }
      } else {
        _maybeShowInitialOfflineToast();
      }
      return;
    }

    _shownInitialOfflineToast = false;
    if (prev != null && !prev.isOnline) {
      if (!_isSplashRoute(loc) && navCtx != null && navCtx.mounted) {
        EvolioToast.show(navCtx, 'Back online');
      }
      _syncAfterReconnect();
    }
  }

  void _syncAfterReconnect() {
    final auth = ref.read(authProvider);
    if (auth.status != AuthStatus.authenticated) return;
    if (auth.user?.isAdmin == true) return;
    unawaited(ref.read(todayTasksProvider.notifier).silentRefresh());
    unawaited(ref.read(allTasksProvider.notifier).silentRefresh());
    unawaited(ref.read(calendarProvider.notifier).silentRefresh());
    if (auth.user?.isProActive == true) {
      unawaited(ref.read(nutritionTodayProvider.notifier).silentRefresh());
      unawaited(ref.read(nutritionCalendarProvider.notifier).silentRefresh());
    }
    unawaited(ref.read(runRepositoryProvider).syncPendingRuns());
    unawaited(_syncProStatusSilently());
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

  void _stopProPolling() {
    _proSyncTimer?.cancel();
    _proSyncTimer = null;
    _currentPollInterval = null;
  }

  void _reconfigureProPolling() {
    if (!mounted) return;
    final auth = ref.read(authProvider);
    final user = auth.user;
    if (auth.status != AuthStatus.authenticated ||
        user == null ||
        user.isAdmin ||
        user.isProActive) {
      _stopProPolling();
      return;
    }

    final paymentStatus = ref.read(paymentStatusProvider).valueOrNull;
    final isPendingPayment = paymentStatus?.latestRequest?.isPending == true;
    final desiredInterval = isPendingPayment
        ? const Duration(seconds: 6)
        : const Duration(seconds: 60);

    if (_proSyncTimer != null && _currentPollInterval == desiredInterval) {
      return;
    }

    _proSyncTimer?.cancel();
    _currentPollInterval = desiredInterval;
    _proSyncTimer = Timer.periodic(desiredInterval, (_) {
      unawaited(_syncProStatusSilently());
    });
  }

  Future<void> _syncProStatusSilently() async {
    if (!mounted || _proSyncInFlight) return;
    if (!ref.read(connectivityProvider).isOnline) return;
    final auth = ref.read(authProvider);
    if (auth.status != AuthStatus.authenticated ||
        auth.user == null ||
        auth.user!.isAdmin) {
      return;
    }
    _proSyncInFlight = true;
    try {
      await ref.read(paymentStatusProvider.notifier).silentRefresh();
    } finally {
      _proSyncInFlight = false;
    }
  }

  void _onProBecameActive() {
    unawaited(ref.read(nutritionTodayProvider.notifier).refresh());
    unawaited(ref.read(nutritionCalendarProvider.notifier).refresh());
    unawaited(ref.read(todayTasksProvider.notifier).silentRefresh());
    _reconfigureProPolling();
  }

  void _maybeShowProWelcome() {
    if (!mounted || _welcomeDialogOpen) return;
    final auth = ref.read(authProvider);
    final user = auth.user;
    if (auth.status != AuthStatus.authenticated ||
        user == null ||
        user.isAdmin) {
      return;
    }

    final proUnlock = ref.read(proUnlockProvider);
    if (!proUnlock.isProActive || !proUnlock.pendingWelcome) return;
    if (ref.read(isAppTourVisibleProvider)) return;

    final router = ref.read(appRouterProvider);
    final loc = router.routerDelegate.currentConfiguration.uri.path;
    const blockedRoutes = {
      '',
      '/',
      '/splash',
      '/onboarding',
      '/login',
      '/register',
      '/admin',
    };
    if (blockedRoutes.contains(loc)) return;

    final navContext = rootNavigatorKey.currentContext;
    if (navContext == null || !navContext.mounted) return;

    _welcomeDialogOpen = true;
    unawaited(ref.read(proUnlockProvider.notifier).acknowledgeWelcome());
    unawaited(
      ProWelcomeModal.show(
        navContext,
        firstName: user.firstName,
        proExpiresAt: user.proExpiresAt,
        onClosed: () {
          _welcomeDialogOpen = false;
        },
      ),
    );
  }

  @override
  void dispose() {
    _stopProPolling();
    if (_listeningRouter != null && _routerListener != null) {
      _listeningRouter!.routerDelegate.removeListener(_routerListener!);
    }
    _routerListener = null;
    _listeningRouter = null;
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      final auth = ref.read(authProvider);
      if (auth.status == AuthStatus.authenticated) {
        if (auth.user?.isAdmin != true) {
          final now = DateTime.now();
          final shouldRunFullSync = _lastResumeSyncAt == null ||
              now.difference(_lastResumeSyncAt!) >=
                  const Duration(seconds: 20);
          final isPendingPayment =
              ref.read(paymentStatusProvider).valueOrNull?.latestRequest
                      ?.isPending ==
                  true;

          if (shouldRunFullSync) {
            _lastResumeSyncAt = now;
            unawaited(ref.read(todayTasksProvider.notifier).silentRefresh());
            unawaited(ref.read(allTasksProvider.notifier).silentRefresh());
            unawaited(ref.read(calendarProvider.notifier).silentRefresh());
            if (auth.user?.isProActive == true) {
              unawaited(
                  ref.read(nutritionTodayProvider.notifier).silentRefresh());
              unawaited(
                  ref.read(nutritionCalendarProvider.notifier).silentRefresh());
            }
            unawaited(ref.read(runRepositoryProvider).syncPendingRuns());
            unawaited(_syncProStatusSilently());
          } else if (isPendingPayment) {
            unawaited(_syncProStatusSilently());
          }

          unawaited(ref.read(activeRunProvider.notifier).hydrateFromNative());
        }
        _reconfigureProPolling();
      }
    } else if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive ||
        state == AppLifecycleState.detached) {
      _stopProPolling();
    }
  }

  @override
  Widget build(BuildContext context) {
    final themeMode = ref.watch(themeProvider);
    final router = ref.watch(appRouterProvider);

    if (_listeningRouter != router) {
      if (_listeningRouter != null && _routerListener != null) {
        _listeningRouter!.routerDelegate.removeListener(_routerListener!);
      }
      _listeningRouter = router;
      _routerListener = () {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted) return;
          _maybeShowProWelcome();
          _maybeShowInitialOfflineToast();
        });
      };
      router.routerDelegate.addListener(_routerListener!);
    }

    ref.listen<ConnectivityState>(connectivityProvider, (prev, next) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _onConnectivityTransition(prev, next);
      });
    });

    ref.listen<AuthState>(authProvider, (prev, next) {
      _reconfigureProPolling();
      if (prev?.status != AuthStatus.authenticated &&
          next.status == AuthStatus.authenticated &&
          next.user != null &&
          !next.user!.isAdmin) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          _maybeShowProWelcome();
        });
      }
    });

    ref.listen(paymentStatusProvider, (_, __) {
      _reconfigureProPolling();
    });

    ref.listen<bool>(isAppTourVisibleProvider, (prev, next) {
      if (prev == true && !next) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          _maybeShowProWelcome();
        });
      }
    });

    ref.listen<ProUnlockState>(proUnlockProvider, (prev, next) {
      if (prev?.isProActive != true && next.isProActive) {
        _onProBecameActive();
      }
      if (next.pendingWelcome) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          _maybeShowProWelcome();
        });
      }
    });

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
