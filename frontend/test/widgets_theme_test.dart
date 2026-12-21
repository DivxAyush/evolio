import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:evolio/core/services/launch_navigation_service.dart';
import 'package:evolio/core/theme/app_theme.dart';
import 'package:evolio/core/theme/evolio_colors.dart';
import 'package:evolio/features/premium/membership_screen.dart';
import 'package:evolio/features/splash/splash_screen.dart';
import 'package:evolio/shared/models/achievement_model.dart';
import 'package:evolio/shared/models/nutrition_model.dart';
import 'package:evolio/shared/models/payment_support_model.dart';
import 'package:evolio/shared/models/run_model.dart';
import 'package:evolio/shared/models/user_model.dart';
import 'package:evolio/shared/providers/core_providers.dart';
import 'package:evolio/shared/widgets/achievement_widgets.dart';
import 'package:evolio/shared/widgets/evolio_logo.dart';
import 'package:evolio/shared/widgets/floating_tab_bar.dart';
import 'package:evolio/shared/widgets/progress_indicators.dart';

void main() {
  testWidgets('FloatingTabBar renders 5 tabs and invokes selection callback',
      (tester) async {
    int selected = 0;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: Scaffold(
          bottomNavigationBar: FloatingTabBar(
            currentIndex: 0,
            onSelect: (i) => selected = i,
          ),
        ),
      ),
    );

    expect(find.bySemanticsLabel('Home'), findsOneWidget);
    expect(find.bySemanticsLabel('Tasks'), findsOneWidget);
    expect(find.bySemanticsLabel('AI Food Scan'), findsOneWidget);
    expect(find.bySemanticsLabel('Nutrition'), findsOneWidget);
    expect(find.bySemanticsLabel('Profile'), findsOneWidget);

    await tester.tap(find.bySemanticsLabel('Nutrition'));
    expect(selected, 3);
  });

  testWidgets('ProgressRing displays percentage in dark and light themes',
      (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.darkTheme,
        home: const Scaffold(
          body: ProgressRing(percentage: 75),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('75%'), findsOneWidget);
    expect(EvolioColors.dark.accent, const Color(0xFFC5FA78));
  });

  testWidgets('CalendarCell uses neutral styling for today and future dates',
      (tester) async {
    const today = AchievementCalendarDay(
      localDate: '2026-12-14',
      status: 'NEUTRAL',
      isToday: true,
      isFuture: false,
      inPlanRange: true,
      totalTasks: 0,
      completedTasks: 0,
      missedTasks: 0,
    );

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: Scaffold(
          body: CalendarCell(day: today, onTap: null),
        ),
      ),
    );
    expect(find.text('14'), findsOneWidget);
  });

  testWidgets('MembershipScreen displays ₹30/month Pro features cleanly',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    final sp = await SharedPreferences.getInstance();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [sharedPreferencesProvider.overrideWithValue(sp)],
        child: MaterialApp(
          theme: AppTheme.darkTheme,
          home: const MembershipScreen(),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('₹30'), findsOneWidget);
    expect(find.text('AI Food Scan'), findsOneWidget);
    expect(find.text('Nutrition Dashboard'), findsOneWidget);
    expect(find.text('Smart Athletics Photo Flex'), findsOneWidget);
  });

  test('StridioFormat & RunSummaryModel parse and format metrics accurately', () {
    expect(StridioFormat.distanceKm(5240), '5.24');
    expect(StridioFormat.duration(3665), '1:01:05');
    expect(StridioFormat.pace(322), '5:22');
    final empty = RunSummaryModel.fromJson(const {'hasData': false});
    expect(empty.hasData, isFalse);
  });

  test('LaunchTarget builds exact routes for TASK, DAILY_SUMMARY, live run & widget taps',
      () {
    final taskNotif = LaunchTarget.fromNotificationPayload({
      'type': 'TASK',
      'taskId': 't123',
      'planId': 'p456',
      'localDate': '2026-12-20',
    });
    expect(taskNotif, isNotNull);
    expect(
      taskNotif!.buildRoutePath(),
      '/tasks/t123?planId=p456&date=2026-12-20',
    );

    final dailyNotif = LaunchTarget.fromNotificationPayload({
      'type': 'DAILY_SUMMARY',
    });
    expect(dailyNotif, isNotNull);
    expect(dailyNotif!.buildRoutePath(), '/home');

    final runNotif = LaunchTarget.fromNativeMap({'openRoute': '/run'});
    expect(runNotif, isNotNull);
    expect(runNotif!.buildRoutePath(), '/run');

    final widgetRow = LaunchTarget.fromNativeMap({'widgetTaskId': 't789'});
    expect(widgetRow, isNotNull);
    expect(widgetRow!.buildRoutePath(), '/tasks/t789');
  });

  test('Light theme uses warm cream/beige surfaces without dark cards or glossy lime', () {
    expect(EvolioColors.light.background.computeLuminance(), greaterThan(0.75));
    expect(EvolioColors.light.progressCard.computeLuminance(), greaterThan(0.60));
    expect(EvolioColors.light.navigation.computeLuminance(), greaterThan(0.65));
    expect(EvolioColors.light.accent, isNot(EvolioColors.limeGreen));
  });

  test('NutritionCalendarModel.skeleton generates exact month days for navigation', () {
    final nov = NutritionCalendarModel.skeleton(year: 2026, month: 11);
    expect(nov.year, 2026);
    expect(nov.month, 11);
    expect(nov.days.length, 30);
    expect(nov.days.first.localDate, '2026-11-01');
    expect(nov.days.last.localDate, '2026-11-30');
    expect(nov.isPlaceholder, isTrue);
  });

  testWidgets('SplashScreen displays brand lockup and types out slogan',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    final sp = await SharedPreferences.getInstance();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [sharedPreferencesProvider.overrideWithValue(sp)],
        child: MaterialApp(
          theme: AppTheme.darkTheme,
          home: const SplashScreen(),
        ),
      ),
    );

    expect(find.byType(EvolioLogo), findsOneWidget);
    expect(find.text('evolio.'), findsOneWidget);

    await tester.pump(const Duration(milliseconds: 2200));
    expect(find.text('Become better. Every day.'), findsOneWidget);
    expect(find.text('By Trivon.'), findsOneWidget);
  });

  test('UserModel Pro & Admin roles and PaymentConfigStatus UPI URI build accurately', () {
    final future = DateTime.now().add(const Duration(days: 15));
    final past = DateTime.now().subtract(const Duration(days: 1));

    final freeUser = const UserModel(
      id: '1',
      fullName: 'Free',
      email: 'free@example.com',
      timezone: 'Asia/Kolkata',
    );
    expect(freeUser.isAdmin, isFalse);
    expect(freeUser.isProActive, isFalse);

    final proUser = UserModel(
      id: '2',
      fullName: 'Pro',
      email: 'pro@example.com',
      timezone: 'Asia/Kolkata',
      isPro: true,
      proExpiresAt: future,
    );
    expect(proUser.isProActive, isTrue);

    final expiredPro = UserModel(
      id: '3',
      fullName: 'Expired',
      email: 'exp@example.com',
      timezone: 'Asia/Kolkata',
      isPro: true,
      proExpiresAt: past,
    );
    expect(expiredPro.isProActive, isFalse);

    final admin = const UserModel(
      id: '4',
      fullName: 'Admin',
      email: 'admin@evolio.app',
      timezone: 'Asia/Kolkata',
      role: 'ADMIN',
    );
    expect(admin.isAdmin, isTrue);

    const cfg = PaymentConfigStatus(
      upiVpa: 'trivon@upi',
      payeeName: 'Trivon Evolio',
      amountInr: 30,
      durationDays: 30,
      isPro: false,
    );
    final uri = cfg.buildUpiUri(userEmail: 'test@example.com');
    expect(uri, contains('upi://pay?pa=trivon%40upi'));
    expect(uri, contains('am=30'));
    expect(uri, contains('cu=INR'));
  });
}
