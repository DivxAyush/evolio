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
import '../core/errors/app_exception.dart';
import '../evopace/evopace_groups_model.dart';
import '../evopace/evopace_groups_provider.dart';
import '../evopace/evopace_provider.dart';
import '../evopace/group_invite_sheet.dart';
import '../shared/providers/pro_unlock_provider.dart';
import '../shared/widgets/evolio_toast.dart';
import '../shared/widgets/pro_expiry_reminder_sheet.dart';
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
  bool _expirySheetOpen = false;
  bool _expirySyncInFlight = false;
  bool _passiveStepsSyncInFlight = false;
  bool _inviteSheetOpen = false;
  final Set<String> _handledGroupInviteIds = <String>{};
  Timer? _invitePollTimer;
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
      _reconfigureInvitePolling();
      _maybeShowProWelcome();
      _maybeShowInitialOfflineToast();
      unawaited(_syncPassiveStepsSilently());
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
    unawaited(_syncPassiveStepsSilently());
    unawaited(_syncProStatusSilently());
  }

  Future<void> _syncPassiveStepsSilently() async {
    if (!mounted || _passiveStepsSyncInFlight) return;
    final auth = ref.read(authProvider);
    final user = auth.user;
    if (auth.status != AuthStatus.authenticated ||
        user == null ||
        user.isAdmin) {
      return;
    }
    _passiveStepsSyncInFlight = true;
    try {
      final native = ref.read(stridioNativeServiceProvider);
      final passive = await native.syncPassiveSteps();
      if (!mounted) return;
      if (passive.todaySteps > 0) {
        ref.read(runSummaryProvider.notifier).updateTodayStepsLocal(
              passive.todaySteps,
            );
      }
      if (!ref.read(connectivityProvider).isOnline ||
          passive.dirtyDailySteps.isEmpty) {
        return;
      }
      await ref.read(dioClientProvider).put(
        '/runs/steps',
        data: {'dailySteps': passive.dirtyDailySteps},
      );
      await native.markStepDatesSynced(passive.dirtyDailySteps.keys.toList());
      if (!mounted) return;
      ref.invalidate(evoPaceDashboardProvider);
      unawaited(ref.read(runSummaryProvider.notifier).silentRefresh());
      unawaited(ref.read(runCalendarProvider.notifier).silentRefresh());
      unawaited(ref.read(evoGroupsProvider.notifier).silentRefresh());
    } catch (_) {
      // Offline or transient failure: Android keeps dirty days for next sync.
    } finally {
      _passiveStepsSyncInFlight = false;
    }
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
    _invitePollTimer?.cancel();
    _invitePollTimer = null;
  }

  void _reconfigureInvitePolling() {
    if (!mounted) return;
    final auth = ref.read(authProvider);
    final user = auth.user;
    if (auth.status != AuthStatus.authenticated ||
        user == null ||
        user.isAdmin) {
      _invitePollTimer?.cancel();
      _invitePollTimer = null;
      return;
    }
    _invitePollTimer ??= Timer.periodic(
      const Duration(seconds: 45),
      (_) {
        if (!mounted || !ref.read(connectivityProvider).isOnline) return;
        unawaited(
          ref.read(pendingGroupInvitesProvider.notifier).silentRefresh(),
        );
      },
    );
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
        ? const Duration(seconds: 20)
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

  String _isoDate(DateTime dt) {
    final y = dt.year.toString().padLeft(4, '0');
    final m = dt.month.toString().padLeft(2, '0');
    final d = dt.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }

  Future<void> _syncAndMaybeShowProExpiryReminder() async {
    if (!mounted || _expirySyncInFlight) return;
    _expirySyncInFlight = true;
    try {
      final auth = ref.read(authProvider);
      final user = auth.user;
      final notifService = ref.read(localNotificationServiceProvider);
      final prefs = ref.read(localPreferencesServiceProvider);

      if (auth.status != AuthStatus.authenticated ||
          user == null ||
          user.isAdmin ||
          !user.isProActive ||
          user.proExpiresAt == null) {
        unawaited(
          notifService.syncProExpiryReminders(
            notificationsEnabled: false,
            isProActive: false,
            proExpiresAt: null,
            privateMode: false,
            playSound: false,
            enableVibration: false,
            alreadyNotifiedToday: true,
          ),
        );
        return;
      }

      final now = DateTime.now();
      final today = DateTime(now.year, now.month, now.day);
      final expiryLocal = user.proExpiresAt!.toLocal();
      final expiryDay =
          DateTime(expiryLocal.year, expiryLocal.month, expiryLocal.day);
      final daysLeft = expiryDay.difference(today).inDays;
      final todayIso = _isoDate(today);
      final expiryKey = user.proExpiresAt!.toUtc().toIso8601String();
      final userPrefs = user.preferences;

      final triggeredImmediate = await notifService.syncProExpiryReminders(
        notificationsEnabled: userPrefs.notificationsEnabled,
        isProActive: user.isProActive,
        proExpiresAt: user.proExpiresAt,
        privateMode: userPrefs.notificationPrivacy,
        playSound: userPrefs.soundEnabled,
        enableVibration: userPrefs.vibrationEnabled,
        alreadyNotifiedToday: prefs.hasTriggeredProExpiryNotifToday(
          user.id,
          todayIso,
          expiryKey,
        ),
      );
      if (triggeredImmediate) {
        await prefs.markProExpiryNotifTriggeredToday(
          user.id,
          todayIso,
          expiryKey,
        );
      }

      if (!mounted ||
          _welcomeDialogOpen ||
          _expirySheetOpen ||
          daysLeft < 1 ||
          daysLeft > 3 ||
          !user.proExpiresAt!.isAfter(now)) {
        return;
      }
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
        '/premium',
      };
      if (blockedRoutes.contains(loc)) return;

      if (prefs.hasSeenProExpiryPopupToday(user.id, todayIso, expiryKey)) {
        return;
      }

      final navContext = rootNavigatorKey.currentContext;
      if (navContext == null || !navContext.mounted) return;

      _expirySheetOpen = true;
      await prefs.markProExpiryPopupSeenToday(user.id, todayIso, expiryKey);
      if (!navContext.mounted) {
        _expirySheetOpen = false;
        return;
      }

      final payCfg = ref.read(paymentStatusProvider).valueOrNull;
      try {
        final wantsRenew = await ProExpiryReminderSheet.show(
          navContext,
          daysLeft: daysLeft,
          expiresAt: user.proExpiresAt!,
          amountInr: payCfg?.amountInr ?? 30,
          durationDays: payCfg?.durationDays ?? 30,
        );
        if (wantsRenew && mounted) {
          final currentLoc =
              router.routerDelegate.currentConfiguration.uri.path;
          if (currentLoc != '/premium') {
            router.push('/premium');
          }
        }
      } finally {
        _expirySheetOpen = false;
      }
    } finally {
      _expirySyncInFlight = false;
    }
  }

  Future<void> _maybeHandlePendingGroupInvites(
    List<EvoGroupPendingInvite> invites,
  ) async {
    if (!mounted || _inviteSheetOpen || invites.isEmpty) return;
    final auth = ref.read(authProvider);
    final user = auth.user;
    if (auth.status != AuthStatus.authenticated ||
        user == null ||
        user.isAdmin) {
      return;
    }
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
      '/premium',
    };
    if (blockedRoutes.contains(loc)) return;

    final unseen = invites
        .where((i) => !_handledGroupInviteIds.contains(i.id))
        .toList();
    if (unseen.isEmpty) return;

    final first = unseen.first;
    _handledGroupInviteIds.add(first.id);

    // Fire local system notification if enabled.
    final prefs = user.preferences;
    if (prefs.notificationsEnabled) {
      unawaited(
        ref.read(localNotificationServiceProvider).showGroupInviteNotification(
              inviteId: first.id,
              inviterName: first.inviterName,
              groupName: first.groupName,
              privateMode: prefs.notificationPrivacy,
              playSound: prefs.soundEnabled,
              enableVibration: prefs.vibrationEnabled,
            ),
      );
    }

    final navContext = rootNavigatorKey.currentContext;
    if (navContext == null || !navContext.mounted) return;

    _inviteSheetOpen = true;
    try {
      final action = await GroupInvitePromptSheet.show(
        navContext,
        invite: first,
        isPro: user.isProActive,
      );
      if (action == null || !mounted) return;
      if (action == GroupInviteAction.accept && !user.isProActive) {
        router.push('/premium');
        return;
      }
      try {
        await ref.read(pendingGroupInvitesProvider.notifier).respondInvite(
              first.id,
              accept: action == GroupInviteAction.accept,
            );
        if (navContext.mounted) {
          EvolioToast.show(
            navContext,
            action == GroupInviteAction.accept
                ? 'Joined ${first.groupName}!'
                : 'Invitation declined.',
          );
          if (action == GroupInviteAction.accept) {
            router.push('/run?tab=groups');
          }
        }
      } on AppException catch (e) {
        if (navContext.mounted) EvolioToast.error(navContext, e.message);
      } catch (_) {}
    } finally {
      _inviteSheetOpen = false;
    }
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
            unawaited(
              ref.read(pendingGroupInvitesProvider.notifier).silentRefresh(),
            );
            unawaited(_syncProStatusSilently());
          } else if (isPendingPayment) {
            unawaited(_syncProStatusSilently());
          }

          unawaited(ref.read(activeRunProvider.notifier).hydrateFromNative());
          unawaited(_syncPassiveStepsSilently());
          unawaited(_syncAndMaybeShowProExpiryReminder());
        }
        _reconfigureProPolling();
        _reconfigureInvitePolling();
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
          unawaited(_syncAndMaybeShowProExpiryReminder());
          unawaited(
            _maybeHandlePendingGroupInvites(
              ref.read(pendingGroupInvitesProvider).valueOrNull ?? const [],
            ),
          );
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
      _reconfigureInvitePolling();
      if (next.status == AuthStatus.unauthenticated) {
        _handledGroupInviteIds.clear();
        unawaited(_syncAndMaybeShowProExpiryReminder());
        return;
      }
      if (next.status == AuthStatus.authenticated &&
          next.user != null &&
          !next.user!.isAdmin &&
          (prev?.status != AuthStatus.authenticated ||
              prev?.user?.proExpiresAt != next.user!.proExpiresAt)) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          _maybeShowProWelcome();
          unawaited(_syncPassiveStepsSilently());
          unawaited(_syncAndMaybeShowProExpiryReminder());
          unawaited(
            ref.read(pendingGroupInvitesProvider.notifier).silentRefresh(),
          );
        });
      }
    });

    ref.listen<AsyncValue<List<EvoGroupPendingInvite>>>(
      pendingGroupInvitesProvider,
      (_, next) {
        final list = next.valueOrNull;
        if (list != null && list.isNotEmpty) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            unawaited(_maybeHandlePendingGroupInvites(list));
          });
        }
      },
    );

    ref.listen(paymentStatusProvider, (_, __) {
      _reconfigureProPolling();
    });

    ref.listen<bool>(isAppTourVisibleProvider, (prev, next) {
      if (prev == true && !next) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          _maybeShowProWelcome();
          unawaited(_syncAndMaybeShowProExpiryReminder());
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
