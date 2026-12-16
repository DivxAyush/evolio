import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/nutrition_model.dart';
import '../models/user_model.dart';
import 'auth_provider.dart';
import 'core_providers.dart';
import 'daily_provider.dart';

final nutritionCalendarMonthProvider = StateProvider<DateTime>((ref) {
  final now = DateTime.now();
  return DateTime(now.year, now.month, 1);
});

class NutritionTodayNotifier extends AsyncNotifier<NutritionDailyView> {
  static const _cacheKey = 'nutrition_today';

  static const _empty = NutritionDailyView(
    localDate: '',
    todayLocalDate: '',
    isToday: true,
    targets: NutritionTargets(),
    totals: MacroTotals(),
    taskTotals: MacroTotals(),
    taskItems: [],
    extraTotals: MacroTotals(),
    extraItems: [],
  );

  @override
  Future<NutritionDailyView> build() async {
    final auth = ref.watch(authProvider);
    if (auth.status != AuthStatus.authenticated) return _empty;

    final userId = auth.user?.id;
    if (userId != null) {
      final cached = ref
          .read(localPreferencesServiceProvider)
          .getCachedScopedJson(userId, _cacheKey);
      if (cached != null) {
        unawaited(silentRefresh());
        return NutritionDailyView.fromJson(cached);
      }
    }

    return _fetch(userId);
  }

  Future<NutritionDailyView> _fetch(String? userId) async {
    final data = await ref.read(dioClientProvider).get('/nutrition/today');
    if (userId != null) {
      await ref
          .read(localPreferencesServiceProvider)
          .cacheScopedJson(userId, _cacheKey, data);
    }
    return NutritionDailyView.fromJson(data);
  }

  Future<void> silentRefresh() async {
    final auth = ref.read(authProvider);
    if (auth.status != AuthStatus.authenticated) return;
    try {
      final fresh = await _fetch(auth.user?.id);
      state = AsyncValue.data(fresh);
    } catch (_) {}
  }

  Future<void> refresh() async {
    if (!state.hasValue) {
      ref.invalidateSelf();
      await future;
      return;
    }
    await silentRefresh();
  }
}

final nutritionTodayProvider =
    AsyncNotifierProvider<NutritionTodayNotifier, NutritionDailyView>(
        NutritionTodayNotifier.new);

final nutritionDayDetailsProvider =
    FutureProvider.family<NutritionDailyView, String>((ref, date) async {
  final data = await ref.read(dioClientProvider).get(
        '/nutrition/today',
        queryParameters: {'date': date},
      );
  return NutritionDailyView.fromJson(data);
});

class NutritionCalendarNotifier extends AsyncNotifier<NutritionCalendarModel> {
  @override
  Future<NutritionCalendarModel> build() async {
    final auth = ref.watch(authProvider);
    final monthDate = ref.watch(nutritionCalendarMonthProvider);
    if (auth.status != AuthStatus.authenticated) {
      return NutritionCalendarModel(
        year: monthDate.year,
        month: monthDate.month,
        todayLocalDate: '',
        targets: const NutritionTargets(),
        days: const [],
      );
    }

    final userId = auth.user?.id;
    final key = 'nutrition_cal_${monthDate.year}_${monthDate.month}';
    if (userId != null) {
      final cached = ref
          .read(localPreferencesServiceProvider)
          .getCachedScopedJson(userId, key);
      if (cached != null) {
        unawaited(silentRefresh());
        return NutritionCalendarModel.fromJson(cached);
      }
    }

    return _fetch(userId, monthDate);
  }

  Future<NutritionCalendarModel> _fetch(
    String? userId,
    DateTime monthDate,
  ) async {
    final data = await ref.read(dioClientProvider).get(
      '/nutrition/calendar',
      queryParameters: {
        'year': monthDate.year,
        'month': monthDate.month,
      },
    );
    if (userId != null) {
      final key = 'nutrition_cal_${monthDate.year}_${monthDate.month}';
      await ref
          .read(localPreferencesServiceProvider)
          .cacheScopedJson(userId, key, data);
    }
    return NutritionCalendarModel.fromJson(data);
  }

  Future<void> silentRefresh() async {
    final auth = ref.read(authProvider);
    if (auth.status != AuthStatus.authenticated) return;
    final monthDate = ref.read(nutritionCalendarMonthProvider);
    try {
      final fresh = await _fetch(auth.user?.id, monthDate);
      state = AsyncValue.data(fresh);
    } catch (_) {}
  }

  Future<void> refresh() async {
    if (!state.hasValue) {
      ref.invalidateSelf();
      await future;
      return;
    }
    await silentRefresh();
  }
}

final nutritionCalendarProvider =
    AsyncNotifierProvider<NutritionCalendarNotifier, NutritionCalendarModel>(
        NutritionCalendarNotifier.new);

final nutritionControllerProvider = Provider<NutritionController>((ref) {
  return NutritionController(ref);
});

class NutritionController {
  NutritionController(this._ref);
  final Ref _ref;

  Future<FoodLogEntry> addFoodLog({
    required String name,
    required int calories,
    double proteinGrams = 0,
    double carbsGrams = 0,
    double fatGrams = 0,
    String notes = '',
    String? mediaId,
    String source = 'MANUAL',
    String? localDate,
  }) async {
    final data = await _ref.read(dioClientProvider).post(
      '/nutrition/logs',
      data: {
        'name': name.trim(),
        'calories': calories,
        'proteinGrams': proteinGrams,
        'carbsGrams': carbsGrams,
        'fatGrams': fatGrams,
        'notes': notes.trim(),
        if (mediaId != null) 'mediaId': mediaId,
        'source': source,
        if (localDate != null) 'localDate': localDate,
      },
    );
    final log = FoodLogEntry.fromJson(data['log'] as Map<String, dynamic>);
    await _refreshAll(localDate);
    return log;
  }

  Future<void> deleteFoodLog(String logId, {String? localDate}) async {
    await _ref.read(dioClientProvider).delete('/nutrition/logs/$logId');
    await _refreshAll(localDate);
  }

  Future<void> _refreshAll(String? date) async {
    await Future.wait([
      _ref.read(nutritionTodayProvider.notifier).silentRefresh(),
      _ref.read(nutritionCalendarProvider.notifier).silentRefresh(),
      _ref.read(todayTasksProvider.notifier).silentRefresh(),
    ]);
    if (date != null && date.isNotEmpty) {
      _ref.invalidate(nutritionDayDetailsProvider(date));
    }
  }
}
