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

final achievementSummaryProvider = FutureProvider<AchievementSummary>((ref) async {
  final auth = ref.watch(authProvider);
  if (auth.status != AuthStatus.authenticated) return AchievementSummary.empty;
  final planId = ref.watch(achievementPlanIdProvider);
  final data = await ref.read(dioClientProvider).get(
    '/achievements/summary',
    queryParameters: {if (planId != null) 'planId': planId},
  );
  final raw = data['summary'] as Map<String, dynamic>?;
  return raw != null ? AchievementSummary.fromJson(raw) : AchievementSummary.empty;
});

final calendarProvider = FutureProvider<AchievementCalendarModel>((ref) async {
  final auth = ref.watch(authProvider);
  final monthDt = ref.watch(achievementSelectedMonthProvider);
  final planId = ref.watch(achievementPlanIdProvider);

  if (auth.status != AuthStatus.authenticated) {
    return AchievementCalendarModel(
      year: monthDt.year,
      month: monthDt.month,
      summary: AchievementSummary.empty,
      days: const [],
    );
  }

  final data = await ref.read(dioClientProvider).get(
    '/achievements/calendar',
    queryParameters: {
      'year': monthDt.year,
      'month': monthDt.month,
      if (planId != null) 'planId': planId,
    },
  );
  return AchievementCalendarModel.fromJson(data);
});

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
