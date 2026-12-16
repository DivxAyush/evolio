import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../features/achievements/achievements_screen.dart';
import '../features/auth/login_screen.dart';
import '../features/auth/register_screen.dart';
import '../features/food_scan/food_preview_screen.dart';
import '../features/food_scan/food_result_screen.dart';
import '../features/food_scan/food_scan_screen.dart';
import '../features/home/home_screen.dart';
import '../features/nutrition/nutrition_screen.dart';
import '../features/onboarding/onboarding_screen.dart';
import '../features/premium/membership_screen.dart';
import '../features/profile/notification_settings_screen.dart';
import '../features/profile/profile_screen.dart';
import '../features/run/stridio_calendar_screen.dart';
import '../features/run/stridio_screen.dart';
import '../features/splash/splash_screen.dart';
import '../features/tasks/task_details_screen.dart';
import '../features/tasks/tasks_screen.dart';
import '../shared/providers/auth_provider.dart';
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

      if (auth.status == AuthStatus.authenticated && isPublicRoute) {
        return '/home';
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
        builder: (context, state) => const AchievementsScreen(),
      ),
      GoRoute(
        path: '/tasks/:taskId',
        parentNavigatorKey: rootNavigatorKey,
        builder: (context, state) {
          final q = state.uri.queryParameters;
          return TaskDetailsScreen(
            taskId: state.pathParameters['taskId']!,
            planId: q['planId'],
            initialCompleted:
                q['completed'] != null ? q['completed'] == 'true' : null,
            localDate: q['date'],
          );
        },
      ),
      GoRoute(
        path: '/scan',
        parentNavigatorKey: rootNavigatorKey,
        builder: (context, state) => const FoodScanScreen(),
      ),
      GoRoute(
        path: '/scan/preview',
        parentNavigatorKey: rootNavigatorKey,
        builder: (context, state) => const FoodPreviewScreen(),
      ),
      GoRoute(
        path: '/scan/result',
        parentNavigatorKey: rootNavigatorKey,
        builder: (context, state) => const FoodResultScreen(),
      ),
      GoRoute(
        path: '/profile/notifications',
        parentNavigatorKey: rootNavigatorKey,
        builder: (context, state) => const NotificationSettingsScreen(),
      ),
      GoRoute(
        path: '/run',
        parentNavigatorKey: rootNavigatorKey,
        builder: (context, state) => const StridioScreen(),
      ),
      GoRoute(
        path: '/run/calendar',
        parentNavigatorKey: rootNavigatorKey,
        builder: (context, state) => const StridioCalendarScreen(),
      ),
      GoRoute(
        path: '/premium',
        parentNavigatorKey: rootNavigatorKey,
        builder: (context, state) => const MembershipScreen(),
      ),
    ],
  );
});

class _SwipeableMainShell extends StatefulWidget {
  const _SwipeableMainShell({required this.location});

  final String location;

  @override
  State<_SwipeableMainShell> createState() => _SwipeableMainShellState();
}

class _SwipeableMainShellState extends State<_SwipeableMainShell> {
  late final PageController _pageController;
  int _pageIndex = 0;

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
  }

  @override
  void didUpdateWidget(covariant _SwipeableMainShell oldWidget) {
    super.didUpdateWidget(oldWidget);
    final target = _routeToPageIndex(widget.location);
    if (target != _pageIndex && _pageController.hasClients) {
      _pageIndex = target;
      _pageController.animateToPage(
        target,
        duration: const Duration(milliseconds: 240),
        curve: Curves.easeOutCubic,
      );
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
    if (_pageIndex == idx) return;
    setState(() => _pageIndex = idx);
    context.go(_routes[idx]);
  }

  void _onSelectTab(int visualIndex) {
    if (visualIndex == 2) {
      context.push('/scan');
      return;
    }
    final targetPage = switch (visualIndex) {
      0 => 0,
      1 => 1,
      3 => 2,
      4 => 3,
      _ => 0,
    };
    if (targetPage != _pageIndex) {
      setState(() => _pageIndex = targetPage);
      _pageController.animateToPage(
        targetPage,
        duration: const Duration(milliseconds: 240),
        curve: Curves.easeOutCubic,
      );
      context.go(_routes[targetPage]);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      extendBody: true,
      body: PageView(
        controller: _pageController,
        onPageChanged: _onPageChanged,
        children: const [
          _KeepAlivePage(child: HomeScreen()),
          _KeepAlivePage(child: TasksScreen()),
          _KeepAlivePage(child: NutritionScreen()),
          _KeepAlivePage(child: ProfileScreen()),
        ],
      ),
      bottomNavigationBar: FloatingTabBar(
        currentIndex: _visualTabIndex,
        onSelect: _onSelectTab,
      ),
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
