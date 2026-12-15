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
import '../features/onboarding/onboarding_screen.dart';
import '../features/plans/plan_details_screen.dart';
import '../features/plans/plans_screen.dart';
import '../features/profile/notification_settings_screen.dart';
import '../features/profile/profile_screen.dart';
import '../features/splash/splash_screen.dart';
import '../features/tasks/task_details_screen.dart';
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
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) {
          return _MainShellScaffold(navigationShell: navigationShell);
        },
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/home',
                builder: (context, state) => const HomeScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/plans',
                builder: (context, state) => const PlansScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/achievements',
                builder: (context, state) => const AchievementsScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/profile',
                builder: (context, state) => const ProfileScreen(),
              ),
            ],
          ),
        ],
      ),
      GoRoute(
        path: '/plans/:planId',
        parentNavigatorKey: rootNavigatorKey,
        builder: (context, state) => PlanDetailsScreen(
          planId: state.pathParameters['planId']!,
        ),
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
    ],
  );
});

class _MainShellScaffold extends StatelessWidget {
  const _MainShellScaffold({required this.navigationShell});

  final StatefulNavigationShell navigationShell;

  int get _visualTabIndex {
    return switch (navigationShell.currentIndex) {
      0 => 0,
      1 => 1,
      2 => 3,
      3 => 4,
      _ => 0,
    };
  }

  void _onSelectTab(BuildContext context, int visualIndex) {
    if (visualIndex == 2) {
      context.push('/scan');
      return;
    }
    final branchIndex = switch (visualIndex) {
      0 => 0,
      1 => 1,
      3 => 2,
      4 => 3,
      _ => 0,
    };
    navigationShell.goBranch(
      branchIndex,
      initialLocation: branchIndex == navigationShell.currentIndex,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      extendBody: true,
      body: navigationShell,
      bottomNavigationBar: FloatingTabBar(
        currentIndex: _visualTabIndex,
        onSelect: (i) => _onSelectTab(context, i),
      ),
    );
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
