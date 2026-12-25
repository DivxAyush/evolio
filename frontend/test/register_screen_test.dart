import 'dart:async';

import 'package:evolio/core/errors/app_exception.dart';
import 'package:evolio/core/theme/app_theme.dart';
import 'package:evolio/features/auth/register_screen.dart';
import 'package:evolio/shared/providers/auth_provider.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

class _FakeRegisterAuthNotifier extends AuthNotifier {
  _FakeRegisterAuthNotifier({this.onRegister});

  final Future<void> Function({
    required String fullName,
    required String email,
    required String password,
    required String confirmPassword,
    double? heightCm,
    double? weightKg,
    String? fitnessGoal,
  })? onRegister;

  int registerCalls = 0;
  double? lastHeightCm;
  double? lastWeightKg;
  String? lastFitnessGoal;

  @override
  AuthState build() => const AuthState(
        status: AuthStatus.unauthenticated,
        onboardingCompleted: true,
      );

  @override
  Future<void> register({
    required String fullName,
    required String email,
    required String password,
    required String confirmPassword,
    String? timezone,
    double? heightCm,
    double? weightKg,
    String? fitnessGoal,
  }) async {
    registerCalls++;
    lastHeightCm = heightCm;
    lastWeightKg = weightKg;
    lastFitnessGoal = fitnessGoal;
    state = state.copyWith(isSubmitting: true);
    try {
      if (onRegister != null) {
        await onRegister!(
          fullName: fullName,
          email: email,
          password: password,
          confirmPassword: confirmPassword,
          heightCm: heightCm,
          weightKg: weightKg,
          fitnessGoal: fitnessGoal,
        );
      }
    } finally {
      state = state.copyWith(isSubmitting: false);
    }
  }
}

Widget _buildRegisterApp({
  required _FakeRegisterAuthNotifier authNotifier,
  Size viewportSize = const Size(390, 844),
  EdgeInsets viewInsets = EdgeInsets.zero,
}) {
  final router = GoRouter(
    initialLocation: '/register',
    routes: [
      GoRoute(
        path: '/register',
        builder: (_, __) => const RegisterScreen(),
      ),
      GoRoute(
        path: '/login',
        builder: (_, __) =>
            const Scaffold(body: Center(child: Text('LOGIN_PAGE'))),
      ),
      GoRoute(
        path: '/home',
        builder: (_, __) =>
            const Scaffold(body: Center(child: Text('HOME_PAGE'))),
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
    'RegisterScreen renders cleanly across 360x800, 390x844, 412x915, 320x640, and keyboard open without overflow',
    (tester) async {
      final sizes = <Size>[
        const Size(360, 800),
        const Size(390, 844),
        const Size(412, 915),
        const Size(320, 640),
      ];

      for (final size in sizes) {
        await tester.binding.setSurfaceSize(size);
        final auth = _FakeRegisterAuthNotifier();
        await tester.pumpWidget(
          _buildRegisterApp(authNotifier: auth, viewportSize: size),
        );
        await tester.pump();

        expect(tester.takeException(), isNull, reason: 'Overflow at $size');
        expect(find.text('Step 1 of 2'), findsOneWidget);
        expect(find.text('Create your account.'), findsOneWidget);
        expect(find.text('Continue'), findsOneWidget);
      }

      // Keyboard open on compact 320x640
      await tester.binding.setSurfaceSize(const Size(320, 640));
      final auth = _FakeRegisterAuthNotifier();
      await tester.pumpWidget(
        _buildRegisterApp(
          authNotifier: auth,
          viewportSize: const Size(320, 640),
          viewInsets: const EdgeInsets.only(bottom: 260),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.text('evolio.'), findsOneWidget);
      expect(find.text('Continue'), findsOneWidget);

      await tester.binding.setSurfaceSize(null);
    },
  );

  testWidgets(
    'Two-step flow validates Step 1, syncs hero slide, preserves inputs on Back, and submits Step 2 fitness profile',
    (tester) async {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(
        const MethodChannel('flutter_timezone'),
        (_) async => 'Asia/Kolkata',
      );
      addTearDown(() {
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(
          const MethodChannel('flutter_timezone'),
          null,
        );
      });

      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      Completer<void>? pendingCompleter;
      bool rejectEmailOnce = true;

      final auth = _FakeRegisterAuthNotifier(
        onRegister: ({
          required fullName,
          required email,
          required password,
          required confirmPassword,
          heightCm,
          weightKg,
          fitnessGoal,
        }) async {
          await pendingCompleter!.future;
          if (rejectEmailOnce) {
            rejectEmailOnce = false;
            throw const ValidationAppException(
              message: 'Email already registered.',
              fieldErrors: {'email': 'Use another email address.'},
            );
          }
        },
      );

      await tester.pumpWidget(_buildRegisterApp(authNotifier: auth));
      await tester.pump();

      // Step 1 initially shows Daily goals hero & blocks Continue on blank form
      expect(find.text('Small steps.\nDaily wins.'), findsOneWidget);
      await tester.tap(find.text('Continue'));
      await tester.pump();
      expect(find.text('Step 1 of 2'), findsOneWidget);
      expect(find.text('Full name is required.'), findsOneWidget);

      // Fill valid Step 1 credentials
      await tester.enterText(find.byType(TextFormField).at(0), 'Ayush Kumar');
      await tester.enterText(
          find.byType(TextFormField).at(1), 'ayush@evolio.in');
      await tester.enterText(find.byType(TextFormField).at(2), 'StrongPass1');
      await tester.enterText(find.byType(TextFormField).at(3), 'StrongPass1');

      await tester.ensureVisible(find.text('Continue'));
      await tester.tap(find.text('Continue'));
      await tester.pumpAndSettle();

      // Step 2 active + hero smoothly synced to Mountain run
      expect(find.text('Step 2 of 2'), findsOneWidget);
      expect(find.text('Your fitness profile.'), findsOneWidget);
      expect(find.text('Go further.\nEvery day.'), findsOneWidget);

      // Back to Step 1 preserves typed inputs
      await tester.tap(find.bySemanticsLabel('Back to Step 1'));
      await tester.pumpAndSettle();
      expect(find.text('Step 1 of 2'), findsOneWidget);
      expect(find.text('Ayush Kumar'), findsOneWidget);
      expect(find.text('ayush@evolio.in'), findsOneWidget);

      // Forward again to Step 2
      await tester.ensureVisible(find.text('Continue'));
      await tester.tap(find.text('Continue'));
      await tester.pumpAndSettle();
      expect(find.text('Step 2 of 2'), findsOneWidget);

      // Fill body metrics + select Weight Loss card
      await tester.enterText(find.byType(TextFormField).at(0), '176');
      await tester.enterText(find.byType(TextFormField).at(1), '74');
      await tester.tap(find.text('Weight Loss'));
      await tester.pump();

      // First submit -> double-submit guarded + server Step-1 error routes back to Step 1
      pendingCompleter = Completer<void>();
      await tester.ensureVisible(find.text('Create Account'));
      await tester.tap(find.text('Create Account'));
      await tester.pump();
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      await tester.tap(find.byType(InkWell).last);
      await tester.pump();
      expect(auth.registerCalls, 1);

      pendingCompleter.complete();
      await tester.pumpAndSettle();
      expect(find.text('Step 1 of 2'), findsOneWidget);
      expect(find.text('Email already registered.'), findsOneWidget);
      expect(find.text('Use another email address.'), findsOneWidget);

      // Proceed to Step 2 and submit cleanly -> navigates to /home
      await tester.ensureVisible(find.text('Continue'));
      await tester.tap(find.text('Continue'));
      await tester.pumpAndSettle();

      pendingCompleter = Completer<void>();
      await tester.ensureVisible(find.text('Create Account'));
      await tester.tap(find.text('Create Account'));
      await tester.pump();
      pendingCompleter.complete();
      await tester.pumpAndSettle();

      expect(auth.lastHeightCm, 176);
      expect(auth.lastWeightKg, 74);
      expect(auth.lastFitnessGoal, 'LOSS');
      expect(find.text('HOME_PAGE'), findsOneWidget);
    },
  );

  testWidgets('Step 1 Back chevron and Sign In link navigate to /login',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final auth = _FakeRegisterAuthNotifier();
    await tester.pumpWidget(_buildRegisterApp(authNotifier: auth));
    await tester.pump();

    await tester.tap(find.bySemanticsLabel('Back to Sign In'));
    await tester.pumpAndSettle();
    expect(find.text('LOGIN_PAGE'), findsOneWidget);

    await tester.pumpWidget(
      _buildRegisterApp(authNotifier: _FakeRegisterAuthNotifier()),
    );
    await tester.pump();
    await tester.ensureVisible(find.text('Sign In'));
    await tester.tap(find.text('Sign In'));
    await tester.pumpAndSettle();
    expect(find.text('LOGIN_PAGE'), findsOneWidget);
  });
}
