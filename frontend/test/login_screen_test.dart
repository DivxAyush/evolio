import 'dart:async';

import 'package:evolio/core/errors/app_exception.dart';
import 'package:evolio/core/theme/app_theme.dart';
import 'package:evolio/features/auth/login_screen.dart';
import 'package:evolio/shared/providers/auth_provider.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

class _FakeAuthNotifier extends AuthNotifier {
  _FakeAuthNotifier({this.onLogin});

  final Future<void> Function(String email, String password)? onLogin;
  int loginCalls = 0;
  String? lastEmail;
  String? lastPassword;

  @override
  AuthState build() => const AuthState(
        status: AuthStatus.unauthenticated,
        onboardingCompleted: true,
      );

  @override
  Future<void> login({
    required String email,
    required String password,
  }) async {
    loginCalls++;
    lastEmail = email;
    lastPassword = password;
    state = state.copyWith(isSubmitting: true);
    try {
      if (onLogin != null) {
        await onLogin!(email, password);
      }
    } finally {
      state = state.copyWith(isSubmitting: false);
    }
  }
}

Widget _buildTestApp({
  required _FakeAuthNotifier authNotifier,
  Size viewportSize = const Size(390, 844),
  EdgeInsets viewInsets = EdgeInsets.zero,
  bool disableAnimations = false,
}) {
  final router = GoRouter(
    initialLocation: '/login',
    routes: [
      GoRoute(
        path: '/login',
        builder: (_, __) => const LoginScreen(),
      ),
      GoRoute(
        path: '/home',
        builder: (_, __) => const Scaffold(body: Center(child: Text('HOME_PAGE'))),
      ),
      GoRoute(
        path: '/register',
        builder: (_, __) =>
            const Scaffold(body: Center(child: Text('REGISTER_PAGE'))),
      ),
    ],
  );

  return ProviderScope(
    key: UniqueKey(),
    overrides: [
      authProvider.overrideWith(() => authNotifier),
    ],
    child: MediaQuery(
      data: MediaQueryData(
        size: viewportSize,
        padding: const EdgeInsets.only(top: 24, bottom: 16),
        viewInsets: viewInsets,
        disableAnimations: disableAnimations,
      ),
      child: MaterialApp.router(
        theme: AppTheme.darkTheme,
        routerConfig: router,
      ),
    ),
  );
}

void main() {
  testWidgets(
    'LoginScreen renders cleanly across 360x800, 390x844, 412x915, 320x640, and keyboard open without overflow',
    (tester) async {
      final sizes = <Size>[
        const Size(360, 800),
        const Size(390, 844),
        const Size(412, 915),
        const Size(320, 640),
      ];

      for (final size in sizes) {
        await tester.binding.setSurfaceSize(size);
        final auth = _FakeAuthNotifier();
        await tester.pumpWidget(_buildTestApp(authNotifier: auth, viewportSize: size));
        await tester.pump();

        expect(tester.takeException(), isNull, reason: 'Overflow at $size');
        expect(find.text('evolio.'), findsOneWidget);
        expect(find.text('Running'), findsOneWidget);
        expect(find.text('Nutrition'), findsOneWidget);
        expect(find.text('Habits'), findsOneWidget);
        expect(find.text('Email address'), findsOneWidget);
        expect(find.text('Password'), findsOneWidget);
        expect(find.text('Sign In'), findsOneWidget);
        expect(find.text('Create Account'), findsOneWidget);
      }

      // Keyboard open on compact 320x640 shrinks hero cleanly & keeps inputs/buttons usable
      await tester.binding.setSurfaceSize(const Size(320, 640));
      final auth = _FakeAuthNotifier();
      await tester.pumpWidget(
        _buildTestApp(
          authNotifier: auth,
          viewportSize: const Size(320, 640),
          viewInsets: const EdgeInsets.only(bottom: 260),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.text('evolio.'), findsOneWidget);
      expect(find.text('Sign In'), findsOneWidget);

      await tester.binding.setSurfaceSize(null);
    },
  );

  testWidgets(
    'Carousel auto-advances 1 -> 2 -> 3 -> 1, supports bidirectional swipe & dots, and preserves form state',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final auth = _FakeAuthNotifier();
      await tester.pumpWidget(_buildTestApp(authNotifier: auth));
      await tester.pump();

      // Slide 1 initially visible
      expect(find.text('Small steps.\nDaily wins.'), findsOneWidget);
      expect(find.text('Daily goals'), findsOneWidget);

      // Loop 1 -> 2 -> 3 -> 1 across 2 full cycles (confirm wraparound without jump)
      await tester.pump(const Duration(seconds: 4));
      await tester.pumpAndSettle();
      expect(find.text('24.8 km'), findsOneWidget);
      expect(find.text('Weekly distance'), findsOneWidget);

      await tester.pump(const Duration(seconds: 4));
      await tester.pumpAndSettle();
      expect(find.text('Go further.\nEvery day.'), findsOneWidget);
      expect(find.text('320 m'), findsOneWidget);

      await tester.pump(const Duration(seconds: 4));
      await tester.pumpAndSettle();
      expect(find.text('Daily goals'), findsOneWidget);

      // Second loop 1 -> 2
      await tester.pump(const Duration(seconds: 4));
      await tester.pumpAndSettle();
      expect(find.text('24.8 km'), findsOneWidget);

      // Type credentials & reveal password before manual swiping & indicator taps
      final emailField = find.byType(TextFormField).at(0);
      final passwordField = find.byType(TextFormField).at(1);
      await tester.enterText(emailField, 'runner@evolio.in');
      await tester.enterText(passwordField, 'MySecret123');
      await tester.tap(find.byIcon(LucideIcons.eye));
      await tester.pump();
      expect(find.byIcon(LucideIcons.eyeOff), findsOneWidget);

      // Tap indicator dot 3 (Mountain run) while focus is held -> verify state intact
      await tester.tap(
        find.bySemanticsLabel('Mountain run, slide 3 of 3'),
      );
      await tester.pumpAndSettle();
      expect(find.text('320 m'), findsOneWidget);
      expect(find.text('runner@evolio.in'), findsOneWidget);
      expect(find.text('MySecret123'), findsOneWidget);
      expect(find.byIcon(LucideIcons.eyeOff), findsOneWidget);

      // While input has focus, autoplay MUST stay paused beyond 4s
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();
      expect(find.text('320 m'), findsOneWidget);

      // Unfocus inputs, then swipe right-to-left (next: 3 -> 1) and left-to-right (prev: 1 -> 3)
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pump();

      await tester.drag(find.byType(PageView), const Offset(-260, 0));
      await tester.pumpAndSettle();
      expect(find.text('Daily goals'), findsOneWidget);

      await tester.drag(find.byType(PageView), const Offset(260, 0));
      await tester.pumpAndSettle();
      expect(find.text('320 m'), findsOneWidget);

      // Background lifecycle pauses autoplay cleanly; resume restores scheduling
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      await tester.pump(const Duration(seconds: 5));
      expect(find.text('320 m'), findsOneWidget);

      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pump();
      await tester.pump(const Duration(seconds: 4));
      await tester.pumpAndSettle();
      expect(find.text('Daily goals'), findsOneWidget);

      // Credentials survived every swipe, dot tap, and lifecycle change
      expect(find.text('runner@evolio.in'), findsOneWidget);
      expect(find.text('MySecret123'), findsOneWidget);
      expect(find.byIcon(LucideIcons.eyeOff), findsOneWidget);
    },
  );

  testWidgets(
    'Reduced motion disables autoplay while allowing indicator selection',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final auth = _FakeAuthNotifier();
      await tester.pumpWidget(
        _buildTestApp(authNotifier: auth, disableAnimations: true),
      );
      await tester.pump();

      await tester.pump(const Duration(seconds: 6));
      await tester.pump();
      expect(find.text('Daily goals'), findsOneWidget);

      await tester.tap(
        find.bySemanticsLabel('Weekly distance, slide 2 of 3'),
      );
      await tester.pump();
      expect(find.text('24.8 km'), findsOneWidget);
    },
  );

  testWidgets(
    'Form validates blank/invalid input, prevents double submission, shows API error, signs in to /home, and navigates to /register',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      // 1. Validation & Create Account route
      final navAuth = _FakeAuthNotifier();
      await tester.pumpWidget(_buildTestApp(authNotifier: navAuth));
      await tester.pump();

      await tester.tap(find.text('Sign In'));
      await tester.pump();
      expect(find.text('Email address is required.'), findsOneWidget);
      expect(find.text('Password is required.'), findsOneWidget);
      expect(navAuth.loginCalls, 0);

      await tester.enterText(find.byType(TextFormField).at(0), 'bad-email');
      await tester.tap(find.text('Sign In'));
      await tester.pump();
      expect(find.text('Please enter a valid email address.'), findsOneWidget);
      expect(navAuth.loginCalls, 0);

      await tester.ensureVisible(find.text('Create Account'));
      await tester.tap(find.text('Create Account'));
      await tester.pumpAndSettle();
      expect(find.text('REGISTER_PAGE'), findsOneWidget);

      // 2. Loading + double-submit guard + error display + success navigation
      Completer<void>? pendingCompleter;
      bool shouldFail = true;
      final auth = _FakeAuthNotifier(
        onLogin: (email, password) async {
          await pendingCompleter!.future;
          if (shouldFail) {
            throw const AppException(message: 'Invalid email or password.');
          }
        },
      );

      await tester.pumpWidget(_buildTestApp(authNotifier: auth));
      await tester.pump();

      await tester.enterText(find.byType(TextFormField).at(0), 'test@evolio.in');
      await tester.enterText(find.byType(TextFormField).at(1), 'secret123');

      pendingCompleter = Completer<void>();
      await tester.tap(find.text('Sign In'));
      await tester.pump();

      // Loading spinner visible; second tap ignored
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      await tester.tap(find.byType(InkWell).last);
      await tester.pump();
      expect(auth.loginCalls, 1);

      pendingCompleter.complete();
      await tester.pumpAndSettle();
      expect(find.text('Invalid email or password.'), findsOneWidget);

      // Successful login navigates to /home
      shouldFail = false;
      pendingCompleter = Completer<void>();
      await tester.tap(find.text('Sign In'));
      await tester.pump();
      pendingCompleter.complete();
      await tester.pumpAndSettle();
      expect(find.text('HOME_PAGE'), findsOneWidget);
    },
  );
}
