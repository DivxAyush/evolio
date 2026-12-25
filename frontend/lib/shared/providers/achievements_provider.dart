import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/achievement_model.dart';
import 'auth_provider.dart';
import 'core_providers.dart';
import 'plans_provider.dart';

class CalendarQuery {
  const CalendarQuery({required this.year, required this.month, this.planId});

  final int year;
  final int month;
  final String? planId;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is CalendarQuery &&
          year == other.year &&
          month == other.month &&
          planId == other.planId;

  @override
  int get hashCode => Object.hash(year, month, planId);
}

final achievementSelectedMonthProvider = StateProvider<DateTime>((ref) {
  final now = DateTime.now();
  return DateTime(now.year, now.month, 1);
});

final achievementPlanIdProvider = StateProvider<String?>((ref) {
  return ref.watch(selectedPlanIdProvider);
});

final achievementsSyncingProvider = StateProvider<bool>((ref) => false);

final achievementSummaryProvider =
    FutureProvider<AchievementSummary>((ref) async {
  final auth = ref.watch(authProvider);
  if (auth.status != AuthStatus.authenticated) return AchievementSummary.empty;
  final planId = ref.watch(achievementPlanIdProvider);
  final data = await ref.read(dioClientProvider).get(
    '/achievements/summary',
    queryParameters: {if (planId != null) 'planId': planId},
  );
  final raw = data['summary'] as Map<String, dynamic>?;
  return raw != null
      ? AchievementSummary.fromJson(raw)
      : AchievementSummary.empty;
});

class AchievementsCalendarNotifier
    extends AsyncNotifier<AchievementCalendarModel> {
  @override
  Future<AchievementCalendarModel> build() async {
    final auth = ref.watch(authProvider);
    final monthDt = ref.watch(achievementSelectedMonthProvider);
    final planId = ref.watch(achievementPlanIdProvider);

    if (auth.status != AuthStatus.authenticated ||
        auth.user?.isAdmin == true) {
      return AchievementCalendarModel(
        year: monthDt.year,
        month: monthDt.month,
        summary: AchievementSummary.empty,
        days: const [],
      );
    }

    final userId = auth.user?.id;
    final cacheKey =
        'ach_cal_${monthDt.year}_${monthDt.month}_${planId ?? 'default'}';
    final prefs = ref.read(localPreferencesServiceProvider);
    final cached =
        userId != null ? prefs.getCachedScopedJson(userId, cacheKey) : null;

    if (cached != null) {
      unawaited(_syncRemoteAndUpdateState(userId, monthDt, planId));
      return AchievementCalendarModel.fromJson(cached);
    }

    return _fetchRemote(userId, monthDt, planId);
  }

  Future<AchievementCalendarModel> _fetchRemote(
    String? userId,
    DateTime monthDt,
    String? planId,
  ) async {
    final data = await ref.read(dioClientProvider).get(
      '/achievements/calendar',
      queryParameters: {
        'year': monthDt.year,
        'month': monthDt.month,
        if (planId != null) 'planId': planId,
      },
    );
    if (userId != null) {
      final cacheKey =
          'ach_cal_${monthDt.year}_${monthDt.month}_${planId ?? 'default'}';
      await ref
          .read(localPreferencesServiceProvider)
          .cacheScopedJson(userId, cacheKey, data);
    }
    return AchievementCalendarModel.fromJson(data);
  }

  Future<void> _syncRemoteAndUpdateState(
    String? userId,
    DateTime monthDt,
    String? planId,
  ) async {
    Future<void>.microtask(() {
      ref.read(achievementsSyncingProvider.notifier).state = true;
    });
    try {
      final fresh = await _fetchRemote(userId, monthDt, planId);
      final curMonth = ref.read(achievementSelectedMonthProvider);
      final curPlan = ref.read(achievementPlanIdProvider);
      if (curMonth.year == monthDt.year &&
          curMonth.month == monthDt.month &&
          curPlan == planId) {
        state = AsyncValue.data(fresh);
      }
    } catch (_) {
    } finally {
      Future<void>.microtask(() {
        ref.read(achievementsSyncingProvider.notifier).state = false;
      });
    }
  }

  Future<void> silentRefresh() async {
    final auth = ref.read(authProvider);
    if (auth.status != AuthStatus.authenticated ||
        auth.user?.isAdmin == true) {
      return;
    }
    final monthDt = ref.read(achievementSelectedMonthProvider);
    final planId = ref.read(achievementPlanIdProvider);
    await _syncRemoteAndUpdateState(auth.user?.id, monthDt, planId);
  }
}

final calendarProvider = AsyncNotifierProvider<AchievementsCalendarNotifier,
    AchievementCalendarModel>(
  AchievementsCalendarNotifier.new,
);

final achievementSuccessRateProvider = Provider<int>((ref) {
  return ref.watch(calendarProvider).valueOrNull?.summary.successRate ?? 0;
});

final achievementDayDetailsProvider =
    FutureProvider.family<AchievementDayDetails, ({String date, String? planId})>(
        (ref, args) async {
  final data = await ref.read(dioClientProvider).get(
    '/achievements/day/${args.date}',
    queryParameters: {if (args.planId != null) 'planId': args.planId},
  );
  return AchievementDayDetails.fromJson(data);
});
