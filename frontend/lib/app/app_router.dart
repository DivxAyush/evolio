import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../features/achievements/achievements_screen.dart';
import '../features/admin/admin_shell_screen.dart';
import '../features/admin/admin_user_detail_screen.dart';
import '../features/auth/login_screen.dart';
import '../features/auth/register_screen.dart';
import '../evobite_ai/evobite_preview_screen.dart';
import '../evobite_ai/evobite_provider.dart';
import '../evobite_ai/evobite_result_screen.dart';
import '../evobite_ai/evobite_scan_screen.dart';
import '../evopace/evopace_badges.dart';
import '../evopace/evopace_calendar_screen.dart';
import '../evopace/evopace_live_screen.dart';
import '../evopace/evopace_model.dart';
import '../evopace/evopace_screen.dart';
import '../features/home/home_screen.dart';
import '../features/nutrition/nutrition_screen.dart';
import '../features/onboarding/onboarding_screen.dart';
import '../features/premium/membership_screen.dart';
import '../features/profile/contact_us_screen.dart';
import '../features/profile/notification_settings_screen.dart';
import '../features/profile/profile_screen.dart';
import '../features/splash/splash_screen.dart';
import '../features/tasks/task_details_screen.dart';
import '../features/tasks/tasks_screen.dart';
import '../shared/providers/auth_provider.dart';
import '../shared/providers/core_providers.dart';
import '../shared/providers/pro_unlock_provider.dart';
import '../shared/widgets/app_tour_overlay.dart';
import '../shared/widgets/evolio_toast.dart';
import '../shared/widgets/floating_tab_bar.dart';

final rootNavigatorKey = GlobalKey<NavigatorState>();

final appRouterProvider = Provider<GoRouter>((ref) {
  final authNotifier = _RouterAuthRefreshNotifier(ref);

  return GoRouter(
    navigatorKey: rootNavigatorKey,
    initialLocation: '/splash',
    refreshListenable: authNotifier,
    redirect: (context, state) {
      final auth = ref.read(authProvider);
      final loc = state.matchedLocation;

      if (loc == '/splash') return null;

      final isPublicRoute =
          loc == '/onboarding' || loc == '/login' || loc == '/register';

      if (auth.status == AuthStatus.unauthenticated && !isPublicRoute) {
        return auth.onboardingCompleted ? '/login' : '/onboarding';
      }

      if (auth.status == AuthStatus.authenticated) {
        final isAdmin = auth.user?.isAdmin == true;
        if (isAdmin && !loc.startsWith('/admin')) {
          return '/admin';
        }
        if (!isAdmin && (isPublicRoute || loc.startsWith('/admin'))) {
          return '/home';
        }
      }

      return null;
    },
    routes: [
      GoRoute(
        path: '/splash',
        builder: (context, state) => const SplashScreen(),
      ),
      GoRoute(
        path: '/onboarding',
        builder: (context, state) => const OnboardingScreen(),
      ),
      GoRoute(
        path: '/login',
        builder: (context, state) => const LoginScreen(),
      ),
      GoRoute(
        path: '/register',
        builder: (context, state) => const RegisterScreen(),
      ),
      GoRoute(
        path: '/admin',
        parentNavigatorKey: rootNavigatorKey,
        builder: (context, state) => const AdminShellScreen(),
      ),
      GoRoute(
        path: '/admin/users/:userId',
        parentNavigatorKey: rootNavigatorKey,
        builder: (context, state) => _BackToHomeGuard(
          fallbackRoute: '/admin',
          child: AdminUserDetailScreen(
            userId: state.pathParameters['userId']!,
          ),
        ),
      ),
      ShellRoute(
        builder: (context, state, child) {
          return _SwipeableMainShell(location: state.matchedLocation);
        },
        routes: [
          GoRoute(
            path: '/home',
            pageBuilder: (context, state) =>
                const NoTransitionPage(child: SizedBox.shrink()),
          ),
          GoRoute(
            path: '/tasks',
            pageBuilder: (context, state) =>
                const NoTransitionPage(child: SizedBox.shrink()),
          ),
          GoRoute(
            path: '/nutrition',
            pageBuilder: (context, state) =>
                const NoTransitionPage(child: SizedBox.shrink()),
          ),
          GoRoute(
            path: '/profile',
            pageBuilder: (context, state) =>
                const NoTransitionPage(child: SizedBox.shrink()),
          ),
        ],
      ),
      GoRoute(
        path: '/plans',
        redirect: (_, __) => '/tasks',
      ),
      GoRoute(
        path: '/plans/:planId',
        redirect: (_, __) => '/tasks',
      ),
      GoRoute(
        path: '/achievements',
        parentNavigatorKey: rootNavigatorKey,
        builder: (context, state) =>
            const _BackToHomeGuard(child: AchievementsScreen()),
      ),
      GoRoute(
        path: '/tasks/:taskId',
        parentNavigatorKey: rootNavigatorKey,
        builder: (context, state) {
          final q = state.uri.queryParameters;
          return _BackToHomeGuard(
            child: TaskDetailsScreen(
              taskId: state.pathParameters['taskId']!,
              planId: q['planId'],
              initialCompleted:
                  q['completed'] != null ? q['completed'] == 'true' : null,
              localDate: q['date'],
            ),
          );
        },
      ),
      GoRoute(
        path: '/scan',
        parentNavigatorKey: rootNavigatorKey,
        builder: (context, state) =>
            const _BackToHomeGuard(child: FoodScanScreen()),
      ),
      GoRoute(
        path: '/scan/preview',
        parentNavigatorKey: rootNavigatorKey,
        builder: (context, state) =>
            const _BackToHomeGuard(child: FoodPreviewScreen()),
      ),
      GoRoute(
        path: '/scan/result',
        parentNavigatorKey: rootNavigatorKey,
        builder: (context, state) =>
            const _BackToHomeGuard(child: FoodResultScreen()),
      ),
      GoRoute(
        path: '/profile/notifications',
        parentNavigatorKey: rootNavigatorKey,
        builder: (context, state) =>
            const _BackToHomeGuard(child: NotificationSettingsScreen()),
      ),
      GoRoute(
        path: '/profile/contact',
        parentNavigatorKey: rootNavigatorKey,
        builder: (context, state) =>
            const _BackToHomeGuard(child: ContactUsScreen()),
      ),
      GoRoute(
        path: '/run',
        parentNavigatorKey: rootNavigatorKey,
        builder: (context, state) => _BackToHomeGuard(
          child: StridioScreen(
            initialTab: state.uri.queryParameters['tab'] == 'groups' ? 1 : 0,
          ),
        ),
      ),
      GoRoute(
        path: '/run/live',
        parentNavigatorKey: rootNavigatorKey,
        builder: (context, state) {
          return const _BackToHomeGuard(
            child: EvoPaceLiveScreen(
              initialActivityType: EvoPaceActivityType.run,
            ),
          );
        },
      ),
      GoRoute(
        path: '/run/calendar',
        parentNavigatorKey: rootNavigatorKey,
        builder: (context, state) =>
            const _BackToHomeGuard(child: StridioCalendarScreen()),
      ),
      GoRoute(
        path: '/run/badges',
        parentNavigatorKey: rootNavigatorKey,
        builder: (context, state) =>
            const _BackToHomeGuard(child: EvoBadgesScreen()),
      ),
      GoRoute(
        path: '/premium',
        parentNavigatorKey: rootNavigatorKey,
        pageBuilder: (context, state) => CustomTransitionPage<void>(
          key: state.pageKey,
          opaque: false,
          barrierDismissible: true,
          barrierColor: Colors.black.withValues(alpha: 0.46),
          transitionDuration: const Duration(milliseconds: 280),
          reverseTransitionDuration: const Duration(milliseconds: 220),
          transitionsBuilder: (context, animation, _, child) {
            final curved = CurvedAnimation(
              parent: animation,
              curve: Curves.easeOutCubic,
              reverseCurve: Curves.easeInCubic,
            );
            return SlideTransition(
              position: Tween<Offset>(
                begin: const Offset(0, 1),
                end: Offset.zero,
              ).animate(curved),
              child: child,
            );
          },
          child: const _BackToHomeGuard(child: MembershipScreen()),
        ),
      ),
    ],
  );
});

class _SwipeableMainShell extends ConsumerStatefulWidget {
  const _SwipeableMainShell({required this.location});

  final String location;

  @override
  ConsumerState<_SwipeableMainShell> createState() =>
      _SwipeableMainShellState();
}

class _SwipeableMainShellState extends ConsumerState<_SwipeableMainShell> {
  late final PageController _pageController;
  final List<GlobalKey> _tabKeys = List.generate(5, (_) => GlobalKey());
  int _pageIndex = 0;
  bool _showTour = false;
  int _tourStep = 0;
  String? _tourCheckedUserId;
  bool _isAnimatingPage = false;
  DateTime? _lastBackPressAt;

  static const _routes = ['/home', '/tasks', '/nutrition', '/profile'];

  int _routeToPageIndex(String loc) {
    final idx = _routes.indexOf(loc);
    return idx >= 0 ? idx : 0;
  }

  @override
  void initState() {
    super.initState();
    _pageIndex = _routeToPageIndex(widget.location);
    _pageController = PageController(initialPage: _pageIndex);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(aiQuotaProvider);
      _maybeStartTour();
    });
  }

  Future<void> _animateToPage(int targetPage, {bool syncRoute = true}) async {
    if (!mounted) return;
    final isAdjacentJump = (targetPage - _pageIndex).abs() <= 1;
    setState(() => _pageIndex = targetPage);
    if (syncRoute) {
      context.go(_routes[targetPage]);
    }
    if (_pageController.hasClients) {
      _isAnimatingPage = true;
      try {
        if (isAdjacentJump) {
          await _pageController.animateToPage(
            targetPage,
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeOutCubic,
          );
        } else {
          // Jump directly across non-adjacent tabs (e.g. Home <-> Settings) so
          // intermediate screens never flash in between.
          _pageController.jumpToPage(targetPage);
        }
      } finally {
        _isAnimatingPage = false;
      }
    }
  }

  void _maybeStartTour() {
    if (!mounted || _showTour) return;
    final user = ref.read(userProvider);
    if (user == null || _tourCheckedUserId == user.id) return;
    _tourCheckedUserId = user.id;
    final shouldStart =
        ref.read(localPreferencesServiceProvider).shouldAutoStartAppTour(user.id);
    final isCurrent = ModalRoute.of(context)?.isCurrent ?? true;
    if (shouldStart && widget.location == '/home' && isCurrent) {
      _goToTourStep(0);
    }
  }

  void _goToTourStep(int stepIndex) {
    if (!mounted) return;
    final clamped = stepIndex.clamp(0, AppTourOverlay.steps.length - 1).toInt();
    final targetVisualTab = AppTourOverlay.steps[clamped].tabIndex;
    final targetPage = switch (targetVisualTab) {
      0 => 0,
      1 => 1,
      2 => 0,
      3 => 2,
      4 => 3,
      _ => 0,
    };
    setState(() {
      _tourStep = clamped;
      _showTour = true;
    });
    ref.read(isAppTourVisibleProvider.notifier).state = true;
    if (_pageIndex != targetPage) {
      _animateToPage(targetPage);
    }
  }

  Future<void> _dismissTour() async {
    final user = ref.read(userProvider);
    if (mounted) {
      setState(() {
        _showTour = false;
        _tourStep = 0;
      });
    }
    ref.read(isAppTourVisibleProvider.notifier).state = false;
    if (user != null) {
      final prefs = ref.read(localPreferencesServiceProvider);
      await prefs.setAppTourPending(user.id, false);
      await prefs.setAppTourCompleted(user.id, true);
    }
    if (mounted && _pageIndex != 0) {
      _animateToPage(0);
    }
  }

  @override
  void didUpdateWidget(covariant _SwipeableMainShell oldWidget) {
    super.didUpdateWidget(oldWidget);
    final target = _routeToPageIndex(widget.location);
    if (target != _pageIndex) {
      _animateToPage(target, syncRoute: false);
    }
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  int get _visualTabIndex {
    return switch (_pageIndex) {
      0 => 0,
      1 => 1,
      2 => 3,
      3 => 4,
      _ => 0,
    };
  }

  void _onPageChanged(int idx) {
    if (_isAnimatingPage || _pageIndex == idx) return;
    setState(() => _pageIndex = idx);
    if (idx == 2) {
      unawaited(
        ref
            .read(proUnlockProvider.notifier)
            .markFeatureSeen(ProFeatureDot.nutritionDashboard),
      );
    }
    context.go(_routes[idx]);
  }

  void _onSelectTab(int visualIndex) {
    if (visualIndex == 2) {
      unawaited(
        ref
            .read(proUnlockProvider.notifier)
            .markFeatureSeen(ProFeatureDot.aiFoodScan),
      );
      context.push('/scan');
      return;
    }
    if (visualIndex == 3) {
      unawaited(
        ref
            .read(proUnlockProvider.notifier)
            .markFeatureSeen(ProFeatureDot.nutritionDashboard),
      );
    }
    final targetPage = switch (visualIndex) {
      0 => 0,
      1 => 1,
      3 => 2,
      4 => 3,
      _ => 0,
    };
    if (targetPage != _pageIndex) {
      _animateToPage(targetPage);
    }
  }

  Future<bool> _handleSystemBack() async {
    final route = ModalRoute.of(context);
    if (route != null && !route.isCurrent) {
      return false;
    }
    if (_showTour) {
      unawaited(_dismissTour());
      return true;
    }
    if (_pageIndex != 0) {
      unawaited(_animateToPage(0));
      return true;
    }
    final now = DateTime.now();
    if (_lastBackPressAt != null &&
        now.difference(_lastBackPressAt!) < const Duration(seconds: 2)) {
      await SystemNavigator.pop();
      return true;
    }
    _lastBackPressAt = now;
    if (mounted) {
      EvolioToast.show(context, 'Press back again to exit');
    }
    return true;
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(userProvider, (_, next) {
      if (next != null && _tourCheckedUserId != next.id) {
        WidgetsBinding.instance.addPostFrameCallback((_) => _maybeStartTour());
      }
    });
    ref.listen<int>(appTourTriggerProvider, (_, __) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _goToTourStep(0);
      });
    });

    final proUnlock = ref.watch(proUnlockProvider);
    final badgedTabs = <int>{
      if (proUnlock.hasDot(ProFeatureDot.aiFoodScan)) 2,
      if (proUnlock.hasDot(ProFeatureDot.nutritionDashboard)) 3,
    };

    return BackButtonListener(
      onBackButtonPressed: _handleSystemBack,
      child: PopScope(
        canPop: false,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop) {
            unawaited(_handleSystemBack());
          }
        },
        child: Stack(
          children: [
            Scaffold(
              extendBody: true,
              body: PageView(
                controller: _pageController,
                physics: _showTour ? const NeverScrollableScrollPhysics() : null,
                onPageChanged: _onPageChanged,
                children: const [
                  _KeepAlivePage(child: HomeScreen()),
                  _KeepAlivePage(child: TasksScreen()),
                  _KeepAlivePage(child: NutritionScreen()),
                  _KeepAlivePage(child: ProfileScreen()),
                ],
              ),
              bottomNavigationBar: FloatingTabBar(
                currentIndex: _showTour
                    ? AppTourOverlay.steps[_tourStep].tabIndex
                    : _visualTabIndex,
                tabKeys: _tabKeys,
                badgedIndices: badgedTabs,
                onSelect: _onSelectTab,
              ),
            ),
            if (_showTour)
              AppTourOverlay(
                stepIndex: _tourStep,
                tabKeys: _tabKeys,
                onStepSelected: _goToTourStep,
                onSkip: _dismissTour,
                onFinish: _dismissTour,
              ),
          ],
        ),
      ),
    );
  }
}

class _BackToHomeGuard extends StatelessWidget {
  const _BackToHomeGuard({
    required this.child,
    this.fallbackRoute = '/home',
  });

  final Widget child;
  final String fallbackRoute;

  @override
  Widget build(BuildContext context) {
    final router = GoRouter.of(context);
    return ListenableBuilder(
      listenable: router.routerDelegate,
      builder: (context, _) {
        final canPopRoute = router.canPop();
        return BackButtonListener(
          onBackButtonPressed: () async {
            final route = ModalRoute.of(context);
            if (route != null && !route.isCurrent) {
              return false;
            }
            if (!router.canPop()) {
              router.go(fallbackRoute);
              return true;
            }
            return false;
          },
          child: PopScope(
            canPop: canPopRoute,
            onPopInvokedWithResult: (didPop, _) {
              if (!didPop && !router.canPop()) {
                router.go(fallbackRoute);
              }
            },
            child: child,
          ),
        );
      },
    );
  }
}

class _KeepAlivePage extends StatefulWidget {
  const _KeepAlivePage({required this.child});

  final Widget child;

  @override
  State<_KeepAlivePage> createState() => _KeepAlivePageState();
}

class _KeepAlivePageState extends State<_KeepAlivePage>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return widget.child;
  }
}

class _RouterAuthRefreshNotifier extends ChangeNotifier {
  _RouterAuthRefreshNotifier(Ref ref) {
    ref.listen<AuthState>(authProvider, (prev, next) {
      if (prev?.status != next.status ||
          prev?.onboardingCompleted != next.onboardingCompleted) {
        notifyListeners();
      }
    });
  }
}
