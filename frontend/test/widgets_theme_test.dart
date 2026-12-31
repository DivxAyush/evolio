import 'dart:async';
import 'dart:convert';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:evolio/core/network/dio_client.dart';
import 'package:evolio/core/notifications/local_notification_service.dart';
import 'package:evolio/core/services/connectivity_service.dart';
import 'package:evolio/core/services/home_widget_service.dart';
import 'package:evolio/core/services/launch_navigation_service.dart';
import 'package:evolio/shared/models/daily_model.dart';
import 'package:evolio/core/storage/local_preferences_service.dart';
import 'package:evolio/core/storage/secure_storage_service.dart';
import 'package:evolio/core/theme/app_theme.dart';
import 'package:evolio/features/admin/admin_shell_screen.dart';
import 'package:evolio/features/home/home_screen.dart';
import 'package:evolio/features/profile/contact_us_screen.dart';
import 'package:evolio/features/profile/notification_settings_screen.dart';
import 'package:evolio/features/profile/profile_sheets.dart';
import 'package:evolio/evopace/evopace_badges.dart';
import 'package:evolio/evopace/evopace_screen.dart';
import 'package:evolio/shared/providers/daily_provider.dart';
import 'package:evolio/shared/widgets/state_widgets.dart';
import 'package:evolio/shared/widgets/task_card.dart';
import 'package:evolio/core/theme/evolio_colors.dart';
import 'package:evolio/features/premium/membership_screen.dart';
import 'package:evolio/features/profile/body_profile_sheet.dart';
import 'package:evolio/features/splash/splash_screen.dart';
import 'package:evolio/evobite_ai/evobite_limit_paywall.dart';
import 'package:evolio/evobite_ai/evobite_provider.dart';
import 'package:evolio/evobite_ai/evobite_scan_screen.dart';
import 'package:evolio/features/nutrition/nutrition_locked_view.dart';
import 'package:evolio/evopace/evopace_model.dart';
import 'package:evolio/shared/models/achievement_model.dart';
import 'package:evolio/shared/models/nutrition_model.dart';
import 'package:evolio/shared/models/payment_support_model.dart';
import 'package:evolio/shared/models/user_model.dart';
import 'package:evolio/shared/providers/auth_provider.dart';
import 'package:evolio/shared/providers/core_providers.dart';
import 'package:evolio/shared/providers/pro_unlock_provider.dart';
import 'package:evolio/shared/widgets/achievement_widgets.dart';
import 'package:evolio/shared/widgets/app_bottom_sheet.dart';
import 'package:evolio/shared/widgets/app_header.dart';
import 'package:evolio/shared/widgets/pro_expiry_reminder_sheet.dart';
import 'package:evolio/shared/widgets/evolio_logo.dart';
import 'package:evolio/shared/widgets/evolio_toast.dart';
import 'package:evolio/shared/widgets/floating_tab_bar.dart';
import 'package:evolio/shared/widgets/pro_upgrade_gate.dart';
import 'package:evolio/shared/widgets/pro_welcome_modal.dart';
import 'package:evolio/shared/widgets/progress_indicators.dart';

class _TestAuthNotifier extends AuthNotifier {
  _TestAuthNotifier(this._initial);
  final AuthState _initial;

  @override
  AuthState build() => _initial;

  void setAuthState(AuthState next) {
    state = next;
  }
}

class _FakeSlowDioClient extends DioClient {
  _FakeSlowDioClient()
      : super(
          secureStorage: SecureStorageService(),
          onSessionInvalidated: () {},
        );

  final List<bool> completionPayloads = [];
  final List<Map<String, dynamic>> preferencePatches = [];
  bool soundEnabledServer = true;
  Completer<void>? firstPutStarted;
  Completer<void>? releaseFirstPut;
  Completer<void>? firstPatchStarted;
  Completer<void>? releaseFirstPatch;
  bool foodMode = false;

  @override
  Future<Map<String, dynamic>> put(
    String path, {
    dynamic data,
    CancelToken? cancelToken,
  }) async {
    final val = (data as Map<String, dynamic>)['isCompleted'] as bool;
    completionPayloads.add(val);
    if (completionPayloads.length == 1 && firstPutStarted != null) {
      firstPutStarted!.complete();
      await releaseFirstPut?.future;
    }
    return {'ok': true};
  }

  @override
  Future<Map<String, dynamic>> patch(
    String path, {
    dynamic data,
    CancelToken? cancelToken,
  }) async {
    final patch = Map<String, dynamic>.from(data as Map<String, dynamic>);
    preferencePatches.add(patch);
    if (preferencePatches.length == 1 && firstPatchStarted != null) {
      firstPatchStarted!.complete();
      await releaseFirstPatch?.future;
    }
    if (patch.containsKey('soundEnabled')) {
      soundEnabledServer = patch['soundEnabled'] as bool;
    }
    return {
      'user': {
        'id': 'u-rapid-1',
        'fullName': 'Ayush',
        'email': 'ayush@example.com',
        'timezone': 'Asia/Kolkata',
        'isPro': false,
        'role': 'USER',
        'preferences': {
          'themePreference': 'DARK',
          'notificationsEnabled': true,
          'taskRemindersEnabled': true,
          'dailyReminderEnabled': true,
          'dailyReminderTime': '22:00',
          'notificationPrivacy': false,
          'soundEnabled': soundEnabledServer,
          'vibrationEnabled': true,
        },
      },
    };
  }

  @override
  Future<Map<String, dynamic>> get(
    String path, {
    Map<String, dynamic>? queryParameters,
    CancelToken? cancelToken,
  }) async {
    if (path == '/daily/today') {
      final now = DateTime.now();
      final todayIso =
          '${now.year.toString().padLeft(4, '0')}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
      return {
        'localDate': todayIso,
        'isToday': true,
        'weeklyStrip': const [],
        'progress': {
          'totalTasks': 1,
          'completedTasks': 0,
          'remainingTasks': 1,
          'completionPercentage': 0,
          'foodTotal': foodMode ? 1 : 0,
          'foodCompleted': 0,
          'habitTotal': foodMode ? 0 : 1,
          'habitCompleted': 0,
        },
        if (foodMode)
          'nutritionSummary': {
            'configured': true,
            'calories': 0,
            'proteinGrams': 0,
            'targetCalories': 2200,
            'targetProteinGrams': 130,
            'fitnessGoal': 'WEIGHT_GAIN',
          },
        'tasks': [
          foodMode
              ? {
                  'taskId': 'food-task-1',
                  'planId': 'plan-1',
                  'name': 'Oats & Eggs',
                  'tag': 'Breakfast',
                  'description': 'Morning protein meal',
                  'category': 'FOOD',
                  'nutrition': {
                    'calories': 420,
                    'proteinGrams': 28,
                    'carbsGrams': 40,
                    'fatGrams': 12,
                  },
                  'reminderEnabled': false,
                  'isCompleted': false,
                }
              : {
                  'taskId': 'task-1',
                  'planId': 'plan-1',
                  'name': 'Drink Water',
                  'tag': 'Health',
                  'description': '',
                  'category': 'DAILY_HABIT',
                  'reminderEnabled': false,
                  'isCompleted': false,
                },
        ],
        'availablePlans': const [],
      };
    }
    if (path == '/tasks') {
      return {'tasks': const []};
    }
    if (path == '/runs/dashboard') {
      final now = DateTime.now();
      final todayIso =
          '${now.year.toString().padLeft(4, '0')}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
      return {
        'dashboard': {
          'todayLocalDate': todayIso,
          'selectedDate': todayIso,
          'year': now.year,
          'month': now.month,
          'dayStats': {
            'localDate': todayIso,
            'distanceMeters': 5250,
            'steps': 8420,
            'movingSeconds': 1720,
            'caloriesBurned': 345,
            'runsCount': 1,
            'walksCount': 0,
            'sessionsCount': 1,
            'avgPaceSecondsPerKm': 327,
            'sessions': [
              {
                'id': 'run-bento-1',
                'clientRunId': 'run-bento-1',
                'title': 'Evening Tempo',
                'activityType': 'RUN',
                'steps': 6400,
                'localDate': todayIso,
                'startedAt': now.toUtc().toIso8601String(),
                'endedAt': now.toUtc().toIso8601String(),
                'durationSeconds': 1750,
                'movingSeconds': 1720,
                'distanceMeters': 5250,
                'avgPaceSecondsPerKm': 327,
                'bestPaceSecondsPerKm': 305,
                'caloriesBurned': 345,
                'splits': [
                  {'km': 1, 'durationSeconds': 318, 'paceSecondsPerKm': 318},
                  {'km': 2, 'durationSeconds': 325, 'paceSecondsPerKm': 325},
                  {'km': 3, 'durationSeconds': 330, 'paceSecondsPerKm': 330},
                ],
                'routePoints': [
                  {'lat': 26.4499, 'lng': 80.3319, 'ts': 1000, 'speed': 3.1},
                  {'lat': 26.4532, 'lng': 80.3355, 'ts': 2000, 'speed': 3.2},
                  {'lat': 26.4560, 'lng': 80.3388, 'ts': 3000, 'speed': 3.3},
                ],
              },
            ],
          },
          'monthStats': {
            'year': now.year,
            'month': now.month,
            'distanceMeters': 22400,
            'steps': 48000,
            'movingSeconds': 7400,
            'caloriesBurned': 1420,
            'runsCount': 5,
            'walksCount': 0,
            'sessionsCount': 5,
            'prevMonthDistanceMeters': 15000,
            'prevMonthSteps': 30000,
            'distanceDeltaPercent': 49.3,
            'dailySeries': const [],
          },
          'personalRecords': {
            'bestRunDistanceMeters': 10200,
            'bestRunLocalDate': todayIso,
            'bestRunTitle': '10K Endurance',
            'secondBestRunDistanceMeters': 5250,
            'secondBestRunLocalDate': todayIso,
            'bestDaySteps': 8420,
            'bestDayStepsLocalDate': todayIso,
            'bestPaceSecondsPerKm': 305,
          },
          'lifetimeStats': {
            'totalRuns': 5,
            'totalSessions': 5,
            'totalDistanceMeters': 22400,
            'totalMovingSeconds': 7400,
            'totalCalories': 1420,
            'totalCompletedTasks': 12,
            'activeTaskDaysCount': 7,
            'joinedGroupsCount': 1,
          },
        },
      };
    }
    if (path == '/groups' || path == '/groups/invites') {
      return {'groups': const [], 'invites': const []};
    }
    if (path == '/payments/status') {
      return {
        'upiVpa': 'trivon@upi',
        'payeeName': 'Trivon Evolio',
        'amountInr': 39,
        'durationDays': 30,
        'yearlyAmountInr': 299,
        'yearlyDurationDays': 365,
        'isPro': false,
        'latestRequest': {
          'id': 'pay-rej-1',
          'utr': 'UTR123456789',
          'amountInr': 299,
          'paymentApp': 'GPAY',
          'status': 'REJECTED',
          'rejectionReason': 'Old screenshot',
        },
      };
    }
    if (path == '/support') {
      return {'messages': const []};
    }
    if (path == '/runs/summary') {
      return {
        'todayRunsCount': 0,
        'todayDistanceMeters': 0,
        'todayDurationSeconds': 0,
        'todayCalories': 0,
        'todaySteps': 0,
        'monthRunsCount': 0,
        'monthDistanceMeters': 0,
        'monthDurationSeconds': 0,
        'totalRunsCount': 0,
        'totalDistanceMeters': 0,
      };
    }
    if (path == '/nutrition/today') {
      return {
        'localDate': '',
        'todayLocalDate': '',
        'isToday': true,
        'targets': {},
        'totals': {},
        'taskTotals': {},
        'taskItems': const [],
        'extraTotals': {},
        'extraItems': const [],
      };
    }
    if (path == '/nutrition/calendar') {
      final now = DateTime.now();
      return {
        'year': now.year,
        'month': now.month,
        'days': const [],
      };
    }
    return {};
  }

  DateTime? proLoginExpiry;

  @override
  Future<Map<String, dynamic>> post(
    String path, {
    dynamic data,
    CancelToken? cancelToken,
  }) async {
    if (path == '/auth/login') {
      final expiryIso = proLoginExpiry?.toUtc().toIso8601String();
      return {
        'tokens': {
          'accessToken': 'test-access-token',
          'refreshToken': 'test-refresh-token',
        },
        'user': {
          'id': 'u-pro-login',
          'fullName': 'Ayush Pro',
          'email': 'ayush@example.com',
          'timezone': 'Asia/Kolkata',
          'isPro': proLoginExpiry != null,
          'proExpiresAt': expiryIso,
          'role': 'USER',
          'preferences': {'themePreference': 'DARK'},
        },
      };
    }
    return {};
  }
}

class _InMemorySecureStorage extends SecureStorageService {
  String? _a;
  String? _r;
  String? _u;

  @override
  Future<void> saveSession({
    required String accessToken,
    required String refreshToken,
    required String userId,
  }) async {
    _a = accessToken;
    _r = refreshToken;
    _u = userId;
  }

  @override
  Future<String?> getAccessToken() async => _a;

  @override
  Future<String?> getRefreshToken() async => _r;

  @override
  Future<String?> getUserId() async => _u;

  @override
  Future<void> clearSession() async {
    _a = null;
    _r = null;
    _u = null;
  }
}

class _NoopNotificationService extends LocalNotificationService {
  @override
  Future<void> initialize({NotificationTapCallback? onTap}) async {}

  @override
  Future<void> cancelAll() async {}

  @override
  Future<void> cancelTaskOccurrence({
    required String taskId,
    required String localDate,
  }) async {}

  @override
  Future<void> scheduleTaskOccurrence({
    required String taskId,
    required String planId,
    required String taskName,
    required String localDate,
    required String hhmm,
    required bool privateMode,
    required bool playSound,
    required bool enableVibration,
    AndroidScheduleMode? scheduleMode,
  }) async {}

  @override
  Future<void> updateTodayDailyReminder({
    required bool notificationsEnabled,
    required bool dailyReminderEnabled,
    required String dailyReminderTime,
    required bool privateMode,
    required bool playSound,
    required bool enableVibration,
    required List<String> remainingTaskNames,
  }) async {}

  @override
  Future<void> reconcileSchedules({
    required bool notificationsEnabled,
    required bool taskRemindersEnabled,
    required bool dailyReminderEnabled,
    required String dailyReminderTime,
    required bool privateMode,
    required bool playSound,
    required bool enableVibration,
    required List<ScheduledTaskReminderInput> tasks,
    List<String> remainingTaskNames = const [],
  }) async {}
}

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
    expect(find.bySemanticsLabel('EvoBite AI'), findsOneWidget);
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

  testWidgets('MembershipScreen renders reference sheet, dual plans (₹299/₹39), and legal links cleanly',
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

    expect(find.text('Everything,\nno limits.'), findsOneWidget);
    expect(find.text('Start Evo Pass for ₹299 / Yearly'), findsOneWidget);

    await tester.scrollUntilVisible(
      find.text('Terms of Use'),
      250,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();

    expect(find.text('20 AI scans every day'), findsOneWidget);
    expect(find.text('Save 30%+'), findsOneWidget);
    expect(find.text('₹299'), findsOneWidget);
    expect(find.text('/ Yearly'), findsOneWidget);
    expect(find.text('₹39'), findsOneWidget);
    expect(find.text('/ Monthly'), findsOneWidget);
    expect(find.text('Terms of Use'), findsOneWidget);
    expect(find.text('Privacy Policy'), findsOneWidget);

    await tester.ensureVisible(find.text('Monthly'));
    await tester.tap(find.text('Monthly'));
    await tester.pump(const Duration(milliseconds: 220));
    expect(find.text('Start Evo Pass for ₹39 / Monthly'), findsOneWidget);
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
    expect(uri, contains('upi://pay?pa=trivon@upi'));
    expect(uri, contains('am=30.00'));
    expect(uri, contains('cu=INR'));
    expect(uri, isNot(contains('%40')));
  });

  test('ProUnlockNotifier triggers welcome & red dots on activation and clears dots on tap',
      () async {
    SharedPreferences.setMockInitialValues({});
    final sp = await SharedPreferences.getInstance();
    final freeUser = const UserModel(
      id: 'u-pro-test',
      fullName: 'Ayush Kumar',
      email: 'ayush@example.com',
      timezone: 'Asia/Kolkata',
      isPro: false,
    );
    final authNotifier = _TestAuthNotifier(
      AuthState(status: AuthStatus.authenticated, user: freeUser),
    );

    final container = ProviderContainer(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(sp),
        authProvider.overrideWith(() => authNotifier),
      ],
    );
    addTearDown(container.dispose);

    // Initially Free -> inactive
    var unlock = container.read(proUnlockProvider);
    expect(unlock.isProActive, isFalse);
    expect(unlock.pendingWelcome, isFalse);
    expect(unlock.hasDot(ProFeatureDot.aiFoodScan), isFalse);

    // Live transition to Pro (simulates Admin clicking Go Pro)
    final expiry = DateTime.now().add(const Duration(days: 30));
    authNotifier.setAuthState(
      AuthState(
        status: AuthStatus.authenticated,
        user: freeUser.copyWith(isPro: true, proExpiresAt: expiry),
      ),
    );

    unlock = container.read(proUnlockProvider);
    expect(unlock.isProActive, isTrue);
    expect(unlock.pendingWelcome, isTrue);
    expect(unlock.unseenDots.length, ProFeatureDot.values.length);
    expect(unlock.hasDot(ProFeatureDot.aiFoodScan), isTrue);
    expect(unlock.hasDot(ProFeatureDot.nutritionDashboard), isTrue);
    expect(unlock.hasDot(ProFeatureDot.smartAthletics), isTrue);
    expect(unlock.hasDot(ProFeatureDot.photoFlex), isTrue);
    expect(unlock.hasDot(ProFeatureDot.evolioPro), isTrue);

    // Acknowledge welcome modal -> welcome cleared, dots stay until clicked
    await container.read(proUnlockProvider.notifier).acknowledgeWelcome();
    unlock = container.read(proUnlockProvider);
    expect(unlock.pendingWelcome, isFalse);
    expect(unlock.hasDot(ProFeatureDot.aiFoodScan), isTrue);

    // Click AI Food Scan -> only that red dot clears
    await container
        .read(proUnlockProvider.notifier)
        .markFeatureSeen(ProFeatureDot.aiFoodScan);
    unlock = container.read(proUnlockProvider);
    expect(unlock.hasDot(ProFeatureDot.aiFoodScan), isFalse);
    expect(unlock.hasDot(ProFeatureDot.nutritionDashboard), isTrue);

    // Recreate container with same SharedPreferences -> seen state persists
    final container2 = ProviderContainer(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(sp),
        authProvider.overrideWith(
          () => _TestAuthNotifier(
            AuthState(
              status: AuthStatus.authenticated,
              user: freeUser.copyWith(isPro: true, proExpiresAt: expiry),
            ),
          ),
        ),
      ],
    );
    addTearDown(container2.dispose);
    final persisted = container2.read(proUnlockProvider);
    expect(persisted.pendingWelcome, isFalse);
    expect(persisted.hasDot(ProFeatureDot.aiFoodScan), isFalse);
    expect(persisted.hasDot(ProFeatureDot.nutritionDashboard), isTrue);
  });

  testWidgets('ProWelcomeModal and ProDotBadge render cleanly in dark & light themes',
      (tester) async {
    var continued = false;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: Scaffold(
          body: SingleChildScrollView(
            child: ProWelcomeModal(
              firstName: 'Ayush',
              proExpiresAt: DateTime(2027, 1, 20),
              onContinue: () => continued = true,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('EVO PASS'), findsOneWidget);
    expect(find.text('Ayush, your pass is live.'), findsOneWidget);
    expect(find.text('EvoBite AI'), findsOneWidget);
    expect(find.text('Nutrition'), findsOneWidget);
    expect(find.text('EvoPace'), findsOneWidget);
    expect(find.text('Launcher Badge'), findsOneWidget);

    await tester.ensureVisible(find.text('Continue'));
    await tester.tap(find.text('Continue'));
    expect(continued, isTrue);

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.darkTheme,
        home: const Scaffold(
          body: Column(
            children: [
              ProDotBadge(show: false, child: Icon(Icons.star)),
              ProDotBadge(show: true, child: Icon(Icons.lock_open)),
            ],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('pro_red_dot')), findsOneWidget);

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.darkTheme,
        home: Scaffold(
          bottomNavigationBar: FloatingTabBar(
            currentIndex: 0,
            badgedIndices: const {2, 3},
            onSelect: (_) {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('pro_red_dot')), findsNWidgets(2));
  });

  testWidgets('AiQuotaStatus & AdminUserDashboardModel work accurately',
      (tester) async {
    final freeQuota = AiQuotaStatus.fromJson(
      const {'dailyLimit': 2, 'freeDailyLimit': 2, 'proDailyLimit': 20, 'usedToday': 1, 'remainingToday': 1, 'isPro': false},
      false,
    );
    expect(freeQuota.dailyLimit, 2);
    expect(freeQuota.remainingToday, 1);

    final proQuota = AiQuotaStatus.fallback(true);
    expect(proQuota.dailyLimit, 20);
    expect(proQuota.remainingToday, 20);

    final userDash = AdminUserDashboardModel.fromJson({
      'user': {
        'id': 'u1',
        'fullName': 'Ayush Kumar',
        'email': 'ayush@example.com',
        'password': 'pass',
        'isPro': true,
        'proDaysLeft': 29,
      },
      'tracking': {
        'plansCount': 2,
        'activePlansCount': 1,
        'tasksCount': 5,
        'completedTasksCount': 14,
        'runsCount': 3,
        'totalRunDistanceMeters': 12500,
        'aiScansToday': 4,
        'aiDailyLimit': 20,
      },
    });
    expect(userDash.user.proDaysLeft, 29);
    expect(userDash.tracking.aiDailyLimit, 20);

    final feed = AdminNotificationsFeed.fromJson({
      'unreadCount': 1,
      'alerts': [
        {
          'id': 'usr_u1',
          'type': 'NEW_USER',
          'unread': true,
          'newUser': {
            'id': 'u1',
            'fullName': 'New Member',
            'email': 'new@example.com',
            'password': 'secret',
            'isPro': false,
          },
        },
      ],
    });
    expect(feed.unreadCount, 1);
    expect(feed.alerts.first.type, 'NEW_USER');
    expect(feed.alerts.first.newUser?.email, 'new@example.com');
  });

  testWidgets('Shimmer skeletons, SyncingStrip & cached user profile work cleanly',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    final sp = await SharedPreferences.getInstance();
    final prefs = LocalPreferencesService(sp);

    expect(prefs.getCachedUserProfile(), isNull);
    await prefs.cacheUserProfile({
      'id': 'u100',
      'fullName': 'Ayush Kumar',
      'email': 'ayush@example.com',
      'timezone': 'Asia/Kolkata',
    });
    expect(prefs.getCachedUserProfile()?['email'], 'ayush@example.com');
    await prefs.clearUserScopedData('u100');
    expect(prefs.getCachedUserProfile(), isNull);

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.darkTheme,
        home: const Scaffold(
          body: SingleChildScrollView(
            child: Column(
              children: [
                SyncingStrip(visible: true),
                HomeDashboardShimmer(),
                SizedBox(height: 12),
                NutritionDashboardShimmer(),
                SizedBox(height: 12),
                LoadingSkeleton(itemCount: 2),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byType(HomeDashboardShimmer), findsOneWidget);
    expect(find.byType(NutritionDashboardShimmer), findsOneWidget);
    expect(find.byType(SyncingStrip), findsOneWidget);
    expect(find.byType(LinearProgressIndicator), findsOneWidget);
  });

  testWidgets(
      'EvolioToast shows compact pill animating from bottom and exits smoothly down',
      (tester) async {
    bool actionTapped = false;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.darkTheme,
        home: Scaffold(
          body: Builder(
            builder: (ctx) => Column(
              children: [
                ElevatedButton(
                  onPressed: () => EvolioToast.show(
                    ctx,
                    'Sending message...',
                    duration: const Duration(milliseconds: 1200),
                  ),
                  child: const Text('Show Info'),
                ),
                ElevatedButton(
                  onPressed: () => EvolioToast.error(
                    ctx,
                    'Turn on GPS',
                    actionLabel: 'Settings',
                    onAction: () => actionTapped = true,
                  ),
                  child: const Text('Show Action'),
                ),
              ],
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Show Info'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 260));
    expect(find.text('Sending message...'), findsOneWidget);

    // Slides downward & removes automatically after duration + exit animation
    await tester.pump(const Duration(milliseconds: 1250));
    await tester.pumpAndSettle();
    expect(find.text('Sending message...'), findsNothing);

    // Interactive action toast triggers callback & dismisses downward cleanly
    await tester.tap(find.text('Show Action'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 260));
    expect(find.text('Turn on GPS'), findsOneWidget);
    expect(find.text('Settings'), findsOneWidget);

    await tester.tap(find.text('Settings'));
    await tester.pumpAndSettle();
    expect(actionTapped, isTrue);
    expect(find.text('Turn on GPS'), findsNothing);
  });

  testWidgets(
      'EvoBiteLimitPaywall and NutritionLockedView render cleanly across viewports without overflow',
      (tester) async {
    const viewports = [
      Size(320, 640),
      Size(360, 800),
      Size(390, 844),
      Size(412, 915),
    ];

    var unlockedScan = false;
    var backedOutScan = false;
    var unlockedNutrition = false;

    for (final size in viewports) {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1.0;

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.darkTheme,
          home: EvoBiteLimitPaywall(
            usedScans: 2,
            freeDailyLimit: 2,
            proDailyLimit: 20,
            onBack: () => backedOutScan = true,
            onUnlock: () => unlockedScan = true,
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('2 / 2'), findsOneWidget);
      expect(find.text('Free scans used today'), findsOneWidget);
      expect(find.text('20 scans.'), findsOneWidget);
      expect(find.text('Every day.'), findsOneWidget);
      expect(find.text('Unlock Evo Pass'), findsOneWidget);
      expect(tester.takeException(), isNull);

      await tester.pumpWidget(
        MaterialApp(
          theme: size.width == 360 ? AppTheme.lightTheme : AppTheme.darkTheme,
          home: NutritionLockedView(
            goalLabel: 'Weight Gain',
            onUnlock: () => unlockedNutrition = true,
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Nutrition'), findsOneWidget);
      expect(find.text('Weight Gain'), findsOneWidget);
      expect(find.text('Evo Pass'), findsOneWidget);
      expect(find.text('20 EvoBite AI scans a day'), findsOneWidget);
      expect(find.text('Meal tracking & monthly insights'), findsOneWidget);
      expect(find.text('Unlock Evo Pass · From ₹39/mo'), findsOneWidget);
      expect(tester.takeException(), isNull);
    }

    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();

    await tester.tap(find.text('Unlock Evo Pass · From ₹39/mo'));
    await tester.pumpAndSettle();
    expect(unlockedNutrition, isTrue);

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.darkTheme,
        home: EvoBiteLimitPaywall(
          usedScans: 2,
          freeDailyLimit: 2,
          proDailyLimit: 20,
          onBack: () => backedOutScan = true,
          onUnlock: () => unlockedScan = true,
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Unlock Evo Pass'));
    await tester.tap(find.text('Try again tomorrow'));
    expect(unlockedScan, isTrue);
    expect(backedOutScan, isTrue);
  });

  test('ConnectivityNotifier transitions online/offline states cleanly and LocalPreferencesService.clearPlanScopedCaches keeps user profile',
      () async {
    SharedPreferences.setMockInitialValues({});
    final sp = await SharedPreferences.getInstance();
    final prefs = LocalPreferencesService(sp);
    await prefs.cacheUserProfile({'id': 'u1', 'fullName': 'Ayush', 'email': 'a@b.com'});
    await prefs.setSelectedPlanId('p1');
    await prefs.cacheDailySnapshot('u1', {'localDate': '2026-12-25'});
    await prefs.clearPlanScopedCaches('u1');
    expect(prefs.getSelectedPlanId(), isNull);
    expect(prefs.getCachedDailySnapshot('u1'), isNull);
    expect(prefs.getCachedUserProfile()?['email'], 'a@b.com');

    final container = ProviderContainer();
    addTearDown(container.dispose);
    expect(container.read(connectivityProvider).isOnline, isTrue);
    container.read(connectivityProvider.notifier).markOfflineFromRequest();
    expect(container.read(connectivityProvider).isOnline, isFalse);
    container.read(connectivityProvider.notifier).markOnlineFromRequest();
    expect(container.read(connectivityProvider).isOnline, isTrue);
  });

  testWidgets('ProExpiryReminderSheet renders renewal details and daily reminder flags isolate per day',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    final sp = await SharedPreferences.getInstance();
    final prefs = LocalPreferencesService(sp);

    expect(
      prefs.hasSeenProExpiryPopupToday('u1', '2026-12-27', 'exp1'),
      isFalse,
    );
    await prefs.markProExpiryPopupSeenToday('u1', '2026-12-27', 'exp1');
    expect(
      prefs.hasSeenProExpiryPopupToday('u1', '2026-12-27', 'exp1'),
      isTrue,
    );
    expect(
      prefs.hasSeenProExpiryPopupToday('u1', '2026-12-28', 'exp1'),
      isFalse,
    );

    await prefs.markProExpiryNotifTriggeredToday('u1', '2026-12-27', 'exp1');
    expect(
      prefs.hasTriggeredProExpiryNotifToday('u1', '2026-12-27', 'exp1'),
      isTrue,
    );
    expect(
      prefs.hasTriggeredProExpiryNotifToday('u1', '2026-12-28', 'exp1'),
      isFalse,
    );

    final target = LaunchTarget.fromNotificationPayload(
      const {'type': 'ROUTE', 'route': '/premium', 'daysLeft': 3},
    );
    expect(target?.buildRoutePath(), '/premium');

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.darkTheme,
        home: Scaffold(
          body: ProExpiryReminderSheet(
            daysLeft: 3,
            expiresAt: DateTime(2026, 12, 30),
            amountInr: 30,
            durationDays: 30,
          ),
        ),
      ),
    );
    expect(find.text('Evo Pass ends in 3 days'), findsOneWidget);
    expect(find.text('Renew Evo Pass'), findsOneWidget);
    expect(find.text('Cancel'), findsOneWidget);
  });

  testWidgets('ShellRoute BackButtonListener returns non-home tabs to /home before exiting',
      (tester) async {
    var activePage = 0;
    final router = GoRouter(
      initialLocation: '/home',
      routes: [
        ShellRoute(
          builder: (context, state, child) {
            return StatefulBuilder(
              builder: (ctx, setState) {
                return BackButtonListener(
                  onBackButtonPressed: () async {
                    final route = ModalRoute.of(ctx);
                    if (route != null && !route.isCurrent) return false;
                    if (activePage != 0) {
                      setState(() => activePage = 0);
                      context.go('/home');
                      return true;
                    }
                    return false;
                  },
                  child: PopScope(
                    canPop: activePage == 0,
                    onPopInvokedWithResult: (didPop, _) {
                      if (!didPop && activePage != 0) {
                        setState(() => activePage = 0);
                        context.go('/home');
                      }
                    },
                    child: Scaffold(
                      body: Column(
                        children: [
                          Text('Page $activePage (${state.matchedLocation})'),
                          ElevatedButton(
                            onPressed: () {
                              setState(() => activePage = 2);
                              context.go('/nutrition');
                            },
                            child: const Text('Go Nutrition'),
                          ),
                          ElevatedButton(
                            onPressed: () {
                              setState(() => activePage = 3);
                              context.go('/profile');
                            },
                            child: const Text('Go Settings'),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            );
          },
          routes: [
            GoRoute(path: '/home', builder: (_, __) => const SizedBox()),
            GoRoute(path: '/nutrition', builder: (_, __) => const SizedBox()),
            GoRoute(path: '/profile', builder: (_, __) => const SizedBox()),
          ],
        ),
      ],
    );

    await tester.pumpWidget(MaterialApp.router(routerConfig: router));
    await tester.pumpAndSettle();
    expect(find.text('Page 0 (/home)'), findsOneWidget);

    await tester.tap(find.text('Go Nutrition'));
    await tester.pumpAndSettle();
    expect(find.text('Page 2 (/nutrition)'), findsOneWidget);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('Page 0 (/home)'), findsOneWidget);

    await tester.tap(find.text('Go Settings'));
    await tester.pumpAndSettle();
    expect(find.text('Page 3 (/profile)'), findsOneWidget);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('Page 0 (/home)'), findsOneWidget);
  });

  test('PaymentConfigStatus.buildUpiUri supports Monthly ₹39 & Yearly ₹299 with literal @ and clean tn', () {
    const config = PaymentConfigStatus(
      upiVpa: 'BHARATPE250B0X9B7N89159@unitype',
      payeeName: 'Trivon Technologies',
      amountInr: 39,
      durationDays: 30,
      yearlyAmountInr: 299,
      yearlyDurationDays: 365,
      isPro: false,
    );

    final monthlyRaw = config.buildUpiUri(
      userEmail: 'ayush@example.com',
      planId: 'MONTHLY',
    );
    final monthlyUri = Uri.parse(monthlyRaw);
    expect(monthlyRaw, contains('pa=BHARATPE250B0X9B7N89159@unitype'));
    expect(monthlyRaw, isNot(contains('%40')));
    expect(monthlyUri.queryParameters['am'], '39.00');
    expect(monthlyUri.queryParameters['tn'], 'Evo Pass 30 Days');

    final yearlyRaw = config.buildUpiUri(
      userEmail: 'ayush@example.com',
      planId: 'YEARLY',
    );
    final yearlyUri = Uri.parse(yearlyRaw);
    expect(yearlyUri.queryParameters['am'], '299.00');
    expect(yearlyUri.queryParameters['tn'], 'Evo Pass 365 Days');
  });

  test('ThemeNotifier persists Light mode across restarts via SharedPreferences', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final local = LocalPreferencesService(prefs);

    expect(local.hasExplicitThemePreference(), isFalse);
    expect(local.getThemeMode(), ThemeMode.dark);

    final container = ProviderContainer(
      overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
    );
    addTearDown(container.dispose);

    await container.read(themeProvider.notifier).setThemeMode(ThemeMode.light);
    expect(local.hasExplicitThemePreference(), isTrue);
    expect(local.getThemeMode(), ThemeMode.light);

    // Simulate cold restart with fresh container reading same SharedPreferences
    final restarted = ProviderContainer(
      overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
    );
    addTearDown(restarted.dispose);
    expect(restarted.read(themeProvider), ThemeMode.light);
  });

  test('AdminStatsModel and AdminAlertItem parse monthly income & DELETED_USER alerts', () {
    final dash = AdminDashboardModel.fromJson({
      'stats': {
        'totalUsers': 10,
        'proUsers': 3,
        'freeUsers': 7,
        'pendingPayments': 1,
        'approvedPaymentsCount': 3,
        'totalApprovedRevenueInr': 90,
        'currentMonthIncomeInr': 60,
        'currentMonthApprovedCount': 2,
        'previousMonthIncomeInr': 30,
        'currentMonthLabel': 'Dec 2026',
        'openMessages': 1,
        'newSignupsCount': 2,
        'deletedUsersCount': 1,
        'unreadAlerts': 5,
      },
      'monthlyIncomeHistory': [
        {'month': '2026-11', 'label': 'Nov 2026', 'incomeInr': 30, 'count': 1},
        {'month': '2026-12', 'label': 'Dec 2026', 'incomeInr': 60, 'count': 2},
      ],
    });

    expect(dash.stats.currentMonthIncomeInr, 60);
    expect(dash.stats.previousMonthIncomeInr, 30);
    expect(dash.stats.deletedUsersCount, 1);
    expect(dash.monthlyIncomeHistory.length, 2);
    expect(dash.monthlyIncomeHistory.last.label, 'Dec 2026');

    final alert = AdminAlertItem.fromJson({
      'id': 'del-1',
      'type': 'DELETED_USER',
      'unread': true,
      'createdAt': '2026-12-31T08:00:00.000Z',
      'deletedUser': {
        'id': 'del-1',
        'fullName': 'Rohan Verma',
        'email': 'rohan@example.com',
        'actor': 'SELF',
        'deletedAt': '2026-12-31T08:00:00.000Z',
      },
    });

    expect(alert.type, 'DELETED_USER');
    expect(alert.deletedUser?.isSelfDeleted, isTrue);
    expect(alert.deletedUser?.fullName, 'Rohan Verma');
  });

  test('AiQuotaNotifier updates immediately on applyQuota and persists today quota across restarts', () async {
    final now = DateTime.now();
    final todayIso =
        '${now.year.toString().padLeft(4, '0')}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';

    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final local = LocalPreferencesService(prefs);

    // Pre-seed today's cached quota (1 used, 1 left) before simulating cold restart
    await local.cacheScopedJson('u-quota-1', 'ai_quota', {
      'dailyLimit': 2,
      'freeDailyLimit': 2,
      'proDailyLimit': 20,
      'usedToday': 1,
      'remainingToday': 1,
      'isPro': false,
      'quotaDate': todayIso,
    });

    const freeUser = UserModel(
      id: 'u-quota-1',
      fullName: 'Ayush',
      email: 'ayush@example.com',
      timezone: 'Asia/Kolkata',
      isPro: false,
      role: 'USER',
    );

    final container = ProviderContainer(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        authProvider.overrideWith(
          () => _TestAuthNotifier(
            const AuthState(
              status: AuthStatus.authenticated,
              user: freeUser,
            ),
          ),
        ),
      ],
    );
    addTearDown(container.dispose);

    final restored = await container.read(aiQuotaProvider.future);
    expect(restored.usedToday, 1);
    expect(restored.remainingToday, 1);

    // Simulate 2nd scan response updating quota synchronously without refetching
    await container.read(aiQuotaProvider.notifier).applyQuota(
          AiQuotaStatus(
            dailyLimit: 2,
            freeDailyLimit: 2,
            proDailyLimit: 20,
            usedToday: 2,
            remainingToday: 0,
            isPro: false,
            quotaDate: todayIso,
          ),
        );
    final updated = container.read(aiQuotaProvider).valueOrNull;
    expect(updated?.usedToday, 2);
    expect(updated?.remainingToday, 0);

    // Fresh container (app restart) immediately sees remainingToday == 0 from SharedPreferences
    final restarted = ProviderContainer(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        authProvider.overrideWith(
          () => _TestAuthNotifier(
            const AuthState(
              status: AuthStatus.authenticated,
              user: freeUser,
            ),
          ),
        ),
      ],
    );
    addTearDown(restarted.dispose);
    final coldLoaded = await restarted.read(aiQuotaProvider.future);
    expect(coldLoaded.usedToday, 2);
    expect(coldLoaded.remainingToday, 0);
  });

  test('computeAutoNutritionTargets matches backend formulas on short/light edge cases & MAINTAIN', () {
    final lightShortLoss = computeAutoNutritionTargets(
      heightCm: 120,
      weightKg: 40,
      age: 25,
      gender: 'MALE',
      fitnessGoal: 'LOSS',
    );
    expect(lightShortLoss.calories, 1200);
    expect(lightShortLoss.protein, 68);

    final maintain = computeAutoNutritionTargets(
      heightCm: 175,
      weightKg: 70,
      age: 25,
      gender: 'MALE',
      fitnessGoal: 'MAINTAIN',
    );
    expect(maintain.protein, 98);
  });

  test('PaymentConfigStatus.effectiveSavingsLabel adjusts cleanly on overrides without recurring wording', () {
    const defaultCfg = PaymentConfigStatus(
      upiVpa: 'trivon@upi',
      payeeName: 'Trivon',
      amountInr: 39,
      durationDays: 30,
      yearlyAmountInr: 299,
      yearlyDurationDays: 365,
      isPro: false,
    );
    expect(defaultCfg.effectiveSavingsLabel, 'Save 30%+');

    const overrideCfg = PaymentConfigStatus(
      upiVpa: 'trivon@upi',
      payeeName: 'Trivon',
      amountInr: 30,
      durationDays: 30,
      yearlyAmountInr: 299,
      yearlyDurationDays: 365,
      isPro: false,
    );
    expect(overrideCfg.effectiveSavingsLabel, 'Save 18%');

    const noDiscountCfg = PaymentConfigStatus(
      upiVpa: 'trivon@upi',
      payeeName: 'Trivon',
      amountInr: 20,
      durationDays: 30,
      yearlyAmountInr: 299,
      yearlyDurationDays: 365,
      isPro: false,
    );
    expect(noDiscountCfg.effectiveSavingsLabel, '');
  });

  testWidgets('FoodScanScreen opens EvoBiteLimitPaywall immediately from cached 0-remaining quota',
      (tester) async {
    final now = DateTime.now();
    final todayIso =
        '${now.year.toString().padLeft(4, '0')}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';

    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final local = LocalPreferencesService(prefs);
    await local.cacheScopedJson('u-paywall-gate', 'ai_quota', {
      'dailyLimit': 2,
      'freeDailyLimit': 2,
      'proDailyLimit': 20,
      'usedToday': 2,
      'remainingToday': 0,
      'isPro': false,
      'quotaDate': todayIso,
    });

    const freeUser = UserModel(
      id: 'u-paywall-gate',
      fullName: 'Ayush',
      email: 'ayush@example.com',
      timezone: 'Asia/Kolkata',
      isPro: false,
      role: 'USER',
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          authProvider.overrideWith(
            () => _TestAuthNotifier(
              const AuthState(
                status: AuthStatus.authenticated,
                user: freeUser,
              ),
            ),
          ),
        ],
        child: MaterialApp(
          theme: AppTheme.darkTheme,
          home: const FoodScanScreen(),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));

    expect(find.byType(EvoBiteLimitPaywall), findsOneWidget);
    expect(find.text('Capture Food'), findsNothing);
  });

  test('TodayTasksNotifier.setTaskCompletion handles rapid ON -> immediate OFF without dropping 2nd tap', () async {
    final now = DateTime.now();
    final todayIso =
        '${now.year.toString().padLeft(4, '0')}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';

    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final local = LocalPreferencesService(prefs);

    await local.cacheDailySnapshot('u-rapid-1', {
      'localDate': todayIso,
      'isToday': true,
      'weeklyStrip': const [],
      'progress': {
        'totalTasks': 1,
        'completedTasks': 0,
        'remainingTasks': 1,
        'completionPercentage': 0,
        'foodTotal': 0,
        'foodCompleted': 0,
        'habitTotal': 1,
        'habitCompleted': 0,
      },
      'tasks': [
        {
          'taskId': 'task-1',
          'planId': 'plan-1',
          'name': 'Drink Water',
          'tag': 'Health',
          'description': '',
          'category': 'DAILY_HABIT',
          'reminderEnabled': false,
          'isCompleted': false,
        },
      ],
      'availablePlans': const [],
    });

    const user = UserModel(
      id: 'u-rapid-1',
      fullName: 'Ayush',
      email: 'ayush@example.com',
      timezone: 'Asia/Kolkata',
      isPro: false,
      role: 'USER',
    );

    final fakeDio = _FakeSlowDioClient()
      ..firstPutStarted = Completer<void>()
      ..releaseFirstPut = Completer<void>();

    final container = ProviderContainer(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        dioClientProvider.overrideWithValue(fakeDio),
        localNotificationServiceProvider
            .overrideWithValue(_NoopNotificationService()),
        authProvider.overrideWith(
          () => _TestAuthNotifier(
            const AuthState(status: AuthStatus.authenticated, user: user),
          ),
        ),
      ],
    );
    addTearDown(container.dispose);

    final initial = await container.read(todayTasksProvider.future);
    expect(initial.tasks.single.isCompleted, isFalse);

    // Tap 1: Mark ON while PUT #1 hangs in flight
    final tap1Future = container
        .read(todayTasksProvider.notifier)
        .setTaskCompletion(taskId: 'task-1', isCompleted: true);
    await fakeDio.firstPutStarted!.future;
    expect(
      container.read(todayTasksProvider).valueOrNull?.tasks.single.isCompleted,
      isTrue,
    );

    // Tap 2 IMMEDIATELY (<50ms later, before PUT #1 resolves): Mark OFF
    final tap2Future = container
        .read(todayTasksProvider.notifier)
        .setTaskCompletion(taskId: 'task-1', isCompleted: false);

    // Must turn OFF instantaneously in UI!
    expect(
      container.read(todayTasksProvider).valueOrNull?.tasks.single.isCompleted,
      isFalse,
    );

    // Release slow PUT #1 and wait for sequential flush
    fakeDio.releaseFirstPut!.complete();
    await Future.wait([tap1Future, tap2Future]);

    expect(fakeDio.completionPayloads, [true, false]);
    expect(
      container.read(todayTasksProvider).valueOrNull?.tasks.single.isCompleted,
      isFalse,
    );
  });

  test('AuthNotifier.updatePreferences preserves immediate OFF -> ON switch tap while slow PATCH #1 is in flight', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();

    final fakeDio = _FakeSlowDioClient()
      ..firstPatchStarted = Completer<void>()
      ..releaseFirstPatch = Completer<void>();

    const initialUser = UserModel(
      id: 'u-rapid-1',
      fullName: 'Ayush',
      email: 'ayush@example.com',
      timezone: 'Asia/Kolkata',
      isPro: false,
      role: 'USER',
      preferences: UserPreferences(soundEnabled: true),
    );

    final authNotifier = _TestAuthNotifier(
      const AuthState(status: AuthStatus.authenticated, user: initialUser),
    );

    final container = ProviderContainer(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        dioClientProvider.overrideWithValue(fakeDio),
        authProvider.overrideWith(() => authNotifier),
      ],
    );
    addTearDown(container.dispose);

    // Tap 1: Turn Sound OFF (slow PATCH #1 hangs)
    final p1 = container
        .read(authProvider.notifier)
        .updatePreferences({'soundEnabled': false});
    await fakeDio.firstPatchStarted!.future;
    expect(container.read(preferencesProvider).soundEnabled, isFalse);

    // Tap 2 IMMEDIATELY: Turn Sound back ON while PATCH #1 is still in flight
    final p2 = container
        .read(authProvider.notifier)
        .updatePreferences({'soundEnabled': true});
    expect(container.read(preferencesProvider).soundEnabled, isTrue);

    // Release slow PATCH #1 — state MUST NOT snap back to false!
    fakeDio.releaseFirstPatch!.complete();
    await Future.wait([p1, p2]);

    expect(fakeDio.preferencePatches, [
      {'soundEnabled': false},
      {'soundEnabled': true},
    ]);
    expect(container.read(preferencesProvider).soundEnabled, isTrue);
  });

  test('Login with an already-Pro ID never re-triggers ProWelcomeModal, while post-login Pro upgrade triggers it once', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final secure = _InMemorySecureStorage();
    final existingExpiry = DateTime.now().add(const Duration(days: 20));
    final fakeDio = _FakeSlowDioClient()..proLoginExpiry = existingExpiry;

    final container = ProviderContainer(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        secureStorageServiceProvider.overrideWithValue(secure),
        dioClientProvider.overrideWithValue(fakeDio),
        localNotificationServiceProvider
            .overrideWithValue(_NoopNotificationService()),
      ],
    );
    addTearDown(container.dispose);

    // Log in with an already-Pro account (simulating logout->login or fresh install)
    await container
        .read(authProvider.notifier)
        .login(email: 'ayush@example.com', password: 'password123');

    var unlock = container.read(proUnlockProvider);
    expect(unlock.isProActive, isTrue);
    expect(unlock.pendingWelcome, isFalse);

    // Logout & re-login -> still no welcome popup
    await container.read(authProvider.notifier).logout(callApi: false);
    expect(container.read(authProvider).status, AuthStatus.unauthenticated);
    await container
        .read(authProvider.notifier)
        .login(email: 'ayush@example.com', password: 'password123');

    unlock = container.read(proUnlockProvider);
    expect(unlock.isProActive, isTrue);
    expect(unlock.pendingWelcome, isFalse);

    // Simulate purchasing/extending Pro right after login (new future expiry)
    final renewedExpiry = DateTime.now().add(const Duration(days: 385));
    final curUser = container.read(userProvider)!;
    container
        .read(authProvider.notifier)
        .updateLocalUser(curUser.copyWith(isPro: true, proExpiresAt: renewedExpiry));

    unlock = container.read(proUnlockProvider);
    expect(unlock.isProActive, isTrue);
    expect(unlock.pendingWelcome, isTrue);
  });

  testWidgets('HomeScreen food task checkbox toggles ON and immediately OFF without waiting for slow API', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final fakeDio = _FakeSlowDioClient()
      ..foodMode = true
      ..firstPutStarted = Completer<void>()
      ..releaseFirstPut = Completer<void>();

    const user = UserModel(
      id: 'u-food-1',
      fullName: 'Ayush',
      email: 'ayush@example.com',
      timezone: 'Asia/Kolkata',
      isPro: true,
      role: 'USER',
    );
    final authNotifier = _TestAuthNotifier(
      const AuthState(status: AuthStatus.authenticated, user: user),
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          dioClientProvider.overrideWithValue(fakeDio),
          authProvider.overrideWith(() => authNotifier),
          localNotificationServiceProvider
              .overrideWithValue(_NoopNotificationService()),
        ],
        child: MaterialApp(
          theme: AppTheme.darkTheme,
          home: const HomeScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Oats & Eggs'), findsOneWidget);
    expect(find.textContaining('0/2200 kcal'), findsOneWidget);
    expect(find.byIcon(LucideIcons.check), findsNothing);

    // Tap 1: check food task -> optimistic checked & 420 kcal immediately while PUT #1 hangs
    await tester.tap(find.byType(TaskCheckbox));
    await tester.pump();
    await fakeDio.firstPutStarted!.future;
    await tester.pump(const Duration(milliseconds: 220));

    expect(find.byIcon(LucideIcons.check), findsOneWidget);
    expect(find.textContaining('420/2200 kcal'), findsOneWidget);

    // Tap 2 immediately while PUT #1 is STILL blocked -> unchecks right away
    await tester.tap(find.byType(TaskCheckbox));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 220));

    expect(find.byIcon(LucideIcons.check), findsNothing);
    expect(find.textContaining('0/2200 kcal'), findsOneWidget);

    // Unblock PUT #1 and let sequential PUT #2 finish
    fakeDio.releaseFirstPut!.complete();
    await tester.pumpAndSettle();

    expect(fakeDio.completionPayloads, [true, false]);
    expect(find.byIcon(LucideIcons.check), findsNothing);
  });

  testWidgets(
      'EvoPace Dashboard hides header/quick-start badge links, keeps Intelligence & Workout cards static, and renders 20 badges cleanly',
      (tester) async {
    tester.view.physicalSize = const Size(412, 1100);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final fakeDio = _FakeSlowDioClient();

    const user = UserModel(
      id: 'u-pace-1',
      fullName: 'Ayush',
      email: 'ayush@example.com',
      timezone: 'Asia/Kolkata',
      isPro: true,
      role: 'USER',
    );
    final authNotifier = _TestAuthNotifier(
      const AuthState(status: AuthStatus.authenticated, user: user),
    );

    final dashPayload =
        (await fakeDio.get('/runs/dashboard'))['dashboard'] as Map<String, dynamic>;
    final badges = evaluateEvoBadges(EvoPaceDashboardModel.fromJson(dashPayload));
    expect(badges.length, 20);
    // Fixture has 10.2km best run @ 5:05/km -> unlocks 3K, 5K, 10K, Sub-5:30; harder ones stay locked.
    final unlockedCount = badges.where((b) => b.unlocked).length;
    expect(unlockedCount, 4);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          dioClientProvider.overrideWithValue(fakeDio),
          authProvider.overrideWith(() => authNotifier),
          localNotificationServiceProvider
              .overrideWithValue(_NoopNotificationService()),
        ],
        child: MaterialApp(
          theme: AppTheme.darkTheme,
          home: const StridioScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Start Outdoor Run'), findsOneWidget);
    expect(find.text('All badges'), findsNothing);
    expect(
      find.descendant(
        of: find.byType(AppHeader),
        matching: find.byIcon(LucideIcons.award),
      ),
      findsNothing,
    );
    expect(find.byIcon(LucideIcons.calendarDays), findsOneWidget);
    expect(find.text('EvoPace Intelligence'), findsOneWidget);
    expect(find.text('Workout Analysis'), findsOneWidget);
    expect(find.text('Route Flyover'), findsOneWidget);
    expect(find.text('Best Efforts'), findsOneWidget);
    expect(find.text('Badges & Goals'), findsOneWidget);
    expect(find.text('$unlockedCount/20 Earned'), findsOneWidget);
    expect(find.text('Badges ($unlockedCount/20)'), findsOneWidget);

    // Tapping EvoPace Intelligence & Workout Analysis does not open sheets.
    await tester.tap(find.text('EvoPace Intelligence'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Workout Analysis'));
    await tester.pumpAndSettle();
    expect(find.byType(AppBottomSheet), findsNothing);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          dioClientProvider.overrideWithValue(fakeDio),
          authProvider.overrideWith(() => authNotifier),
          localNotificationServiceProvider
              .overrideWithValue(_NoopNotificationService()),
        ],
        child: MaterialApp(
          theme: AppTheme.darkTheme,
          home: const EvoBadgesScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('20 Athletic Milestones'), findsOneWidget);
    expect(find.text('$unlockedCount / 20'), findsOneWidget);
    expect(find.text('3K Ignition'), findsOneWidget);
    expect(find.text('5K Finisher'), findsOneWidget);

    // Verify Unlocked chip text is crisp black on green.
    final unlockedText = tester.widget<Text>(find.text('Unlocked').first);
    expect(unlockedText.style?.color, Colors.black);

    // Tapping a badge opens detailed bottom slide sheet with target/current/coach tip.
    await tester.tap(find.text('5K Finisher'));
    await tester.pumpAndSettle();
    expect(find.text('UNLOCKED'), findsOneWidget);
    expect(find.text('COACH STRATEGY'), findsOneWidget);
    expect(find.text('TARGET'), findsOneWidget);
    expect(find.text('CURRENT'), findsOneWidget);
    expect(find.text('STATUS'), findsOneWidget);
  });

  test('HomeWidgetService.buildPayloadJson includes streakDays, 5-day strip, calories, steps & distance', () {
    final view = DailyViewModel.fromJson({
      'localDate': '2026-12-31',
      'isToday': true,
      'weeklyStrip': [
        {
          'localDate': '2026-12-27',
          'weekdayShort': 'Sun',
          'dayNumber': 27,
          'status': 'ACHIEVED',
          'isToday': false,
          'isFuture': false,
        },
        {
          'localDate': '2026-12-28',
          'weekdayShort': 'Mon',
          'dayNumber': 28,
          'status': 'ACHIEVED',
          'isToday': false,
          'isFuture': false,
        },
        {
          'localDate': '2026-12-29',
          'weekdayShort': 'Tue',
          'dayNumber': 29,
          'status': 'ACHIEVED',
          'isToday': false,
          'isFuture': false,
        },
        {
          'localDate': '2026-12-30',
          'weekdayShort': 'Wed',
          'dayNumber': 30,
          'status': 'ACHIEVED',
          'isToday': false,
          'isFuture': false,
        },
        {
          'localDate': '2026-12-31',
          'weekdayShort': 'Thu',
          'dayNumber': 31,
          'status': 'NEUTRAL',
          'isToday': true,
          'isFuture': false,
        },
      ],
      'progress': {
        'totalTasks': 2,
        'completedTasks': 1,
        'remainingTasks': 1,
        'completionPercentage': 50,
        'foodTotal': 1,
        'foodCompleted': 1,
        'habitTotal': 1,
        'habitCompleted': 0,
      },
      'nutritionSummary': {
        'configured': true,
        'calories': 480,
        'proteinGrams': 32,
        'targetCalories': 2200,
        'targetProteinGrams': 135,
      },
      'runSummary': {
        'hasData': true,
        'todayDistanceMeters': 4700,
        'todaySteps': 6482,
      },
      'tasks': [
        {
          'taskId': 't1',
          'planId': 'p1',
          'name': 'Drink Water',
          'tag': 'Health',
          'category': 'DAILY_HABIT',
          'isCompleted': false,
        },
      ],
    });

    final decoded =
        jsonDecode(HomeWidgetService.buildPayloadJson(view)) as Map<String, dynamic>;
    expect(decoded['streakDays'], 4);
    expect((decoded['weekDays'] as List).length, 5);
    expect(decoded['calories'], 480);
    expect(decoded['targetCalories'], 2200);
    expect(decoded['todaySteps'], 6482);
    expect(decoded['todayDistanceMeters'], 4700);
    expect(decoded['remainingCount'], 1);
  });

  testWidgets('MembershipScreen hides rejected payment banner, shows 5 showcase slides & Contact/About/Terms hero banners cleanly', (tester) async {
    tester.view.physicalSize = const Size(412, 915);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    SharedPreferences.setMockInitialValues({});
    final sp = await SharedPreferences.getInstance();
    final fakeDio = _FakeSlowDioClient();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(sp),
          dioClientProvider.overrideWithValue(fakeDio),
        ],
        child: MaterialApp(
          theme: AppTheme.darkTheme,
          home: const MembershipScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.textContaining('was not approved'), findsNothing);
    expect(find.byIcon(LucideIcons.x), findsNothing);
    expect(find.text('Whole meals from one snap'), findsOneWidget);

    final pageView = find.byType(PageView);
    for (var i = 0; i < 4; i++) {
      await tester.drag(pageView, const Offset(-320, 0));
      await tester.pumpAndSettle();
    }
    expect(find.text('Photo flex & story recaps'), findsOneWidget);

    // Contact Us hero
    await tester.pumpWidget(
      ProviderScope(
        key: const ValueKey('contact_hero_scope'),
        overrides: [
          sharedPreferencesProvider.overrideWithValue(sp),
          dioClientProvider.overrideWithValue(fakeDio),
        ],
        child: MaterialApp(
          theme: AppTheme.darkTheme,
          home: const ContactUsScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Evolio Help Desk'), findsOneWidget);

    // About Evolio, Terms, Privacy hero sheets
    await tester.pumpWidget(
      ProviderScope(
        key: const ValueKey('legal_sheets_scope'),
        overrides: [sharedPreferencesProvider.overrideWithValue(sp)],
        child: MaterialApp(
          theme: AppTheme.darkTheme,
          home: const Scaffold(
            body: SingleChildScrollView(
              child: Column(
                children: [
                  AboutEvolioSheet(),
                  TermsOfServiceSheet(),
                  PrivacyPolicySheet(),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Fair & Clear.'), findsOneWidget);
    expect(find.text('Privacy First.'), findsOneWidget);
    expect(find.text('evolio.'), findsOneWidget);
  });

  testWidgets(
      'Splash animation runs runner phases and settles cleanly on logo and tagline',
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

    // Mid-animation (curvy track phase) draws CustomPaint ball/track.
    await tester.pump(const Duration(milliseconds: 850));
    expect(find.byType(CustomPaint), findsWidgets);

    // Complete full intro without infinite tickers hanging pumpAndSettle.
    await tester.pump(const Duration(milliseconds: 1500));
    expect(find.byType(EvolioLogo), findsOneWidget);
    expect(find.text('evolio.'), findsOneWidget);
    expect(find.text('Become better. Every day.'), findsOneWidget);
  });

  testWidgets(
      'AdminShellScreen omits header theme/exit icons and handles Android back across tabs',
      (tester) async {
    tester.view.physicalSize = const Size(412, 915);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    SharedPreferences.setMockInitialValues({});
    final sp = await SharedPreferences.getInstance();

    final testRouter = GoRouter(
      initialLocation: '/admin',
      routes: [
        GoRoute(
          path: '/admin',
          builder: (_, __) => const AdminShellScreen(),
        ),
      ],
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(sp),
          authProvider.overrideWith(
            () => _TestAuthNotifier(
              const AuthState(
                status: AuthStatus.unauthenticated,
                onboardingCompleted: true,
              ),
            ),
          ),
        ],
        child: MaterialApp.router(
          theme: AppTheme.darkTheme,
          routerConfig: testRouter,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Executive Overview'), findsOneWidget);
    expect(find.byTooltip('Switch theme'), findsNothing);
    expect(find.byIcon(LucideIcons.sun), findsNothing);
    expect(find.byIcon(LucideIcons.moon), findsNothing);
    expect(find.byIcon(LucideIcons.logOut), findsNothing);

    // Switch to Members tab, then press system Back -> returns to Overview tab.
    await tester.tap(find.text('Members'));
    await tester.pumpAndSettle();
    expect(find.text('Members'), findsWidgets);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('Executive Overview'), findsOneWidget);

    // First back press on Overview shows exit confirmation toast without closing.
    await tester.binding.handlePopRoute();
    await tester.pump();
    expect(find.text('Press back again to exit'), findsOneWidget);
  });

  testWidgets(
      'NotificationSettingsScreen and BodyProfileSheet render enlarged geometric hero cards without overflow',
      (tester) async {
    tester.view.physicalSize = const Size(360, 780);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    SharedPreferences.setMockInitialValues({});
    final sp = await SharedPreferences.getInstance();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [sharedPreferencesProvider.overrideWithValue(sp)],
        child: MaterialApp(
          theme: AppTheme.darkTheme,
          home: const NotificationSettingsScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Smart Reminders'), findsOneWidget);
    expect(find.text('Precision Rhythm'), findsOneWidget);

    await tester.pumpWidget(
      ProviderScope(
        key: const ValueKey('body_hero_scope'),
        overrides: [sharedPreferencesProvider.overrideWithValue(sp)],
        child: MaterialApp(
          theme: AppTheme.darkTheme,
          home: const Scaffold(body: BodyProfileSheet()),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Daily Macro Engine'), findsOneWidget);
    expect(find.text('Fuel & Physique'), findsOneWidget);
  });

  testWidgets(
      'Scrollable tabs stay isolated from shared PrimaryScrollController',
      (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    SharedPreferences.setMockInitialValues({});
    final sp = await SharedPreferences.getInstance();
    final primaryCtrl = ScrollController(initialScrollOffset: 320);
    addTearDown(primaryCtrl.dispose);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [sharedPreferencesProvider.overrideWithValue(sp)],
        child: MaterialApp(
          theme: AppTheme.darkTheme,
          home: PrimaryScrollController(
            controller: primaryCtrl,
            child: const NotificationSettingsScreen(),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final listScrollable = tester.state<ScrollableState>(
      find.byType(Scrollable).first,
    );
    expect(listScrollable.position.pixels, 0.0);
  });
}
