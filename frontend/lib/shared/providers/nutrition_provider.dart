import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/errors/app_exception.dart';
import '../../core/utils/date_utils.dart';
import '../models/nutrition_model.dart';
import '../models/user_model.dart';
import 'auth_provider.dart';
import 'core_providers.dart';
import 'daily_provider.dart';

final nutritionSyncingProvider = StateProvider<bool>((ref) => false);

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
    if (auth.status != AuthStatus.authenticated ||
        auth.user?.isProActive != true) {
      return _empty;
    }

    final userId = auth.user?.id;
    if (userId != null) {
      final cached = ref
          .read(localPreferencesServiceProvider)
          .getCachedScopedJson(userId, _cacheKey);
      if (cached != null) {
        final cachedView = NutritionDailyView.fromJson(cached);
        final todayIso = EvolioDateUtils.toIsoDate(DateTime.now());
        if (cachedView.todayLocalDate == todayIso) {
          unawaited(silentRefresh());
          return cachedView;
        }
      }
    }

    return _fetch(userId);
  }

  Future<NutritionDailyView> _fetch(String? userId) async {
    try {
      final data = await ref.read(dioClientProvider).get('/nutrition/today');
      if (userId != null) {
        await ref
            .read(localPreferencesServiceProvider)
            .cacheScopedJson(userId, _cacheKey, data);
      }
      return NutritionDailyView.fromJson(data);
    } catch (e) {
      if ((e is NetworkOfflineException || e is TimeoutAppException) &&
          userId != null) {
        final cached = ref
            .read(localPreferencesServiceProvider)
            .getCachedScopedJson(userId, _cacheKey);
        if (cached != null) {
          return NutritionDailyView.fromJson(cached);
        }
      }
      rethrow;
    }
  }

  Future<void> silentRefresh() async {
    final auth = ref.read(authProvider);
    if (auth.status != AuthStatus.authenticated ||
        auth.user?.isProActive != true) {
      return;
    }
    Future<void>.microtask(() {
      ref.read(nutritionSyncingProvider.notifier).state = true;
    });
    try {
      final fresh = await _fetch(auth.user?.id);
      state = AsyncValue.data(fresh);
    } catch (_) {
    } finally {
      Future<void>.microtask(() {
        ref.read(nutritionSyncingProvider.notifier).state = false;
      });
    }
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
    if (auth.status != AuthStatus.authenticated ||
        auth.user?.isProActive != true) {
      return NutritionCalendarModel.skeleton(
        year: monthDate.year,
        month: monthDate.month,
      );
    }

    final userId = auth.user?.id;
    final key = 'nutrition_cal_${monthDate.year}_${monthDate.month}';
    if (userId != null) {
      final cached = ref
          .read(localPreferencesServiceProvider)
          .getCachedScopedJson(userId, key);
      if (cached != null) {
        unawaited(_refreshForMonth(userId, monthDate));
        return NutritionCalendarModel.fromJson(cached);
      }
    }

    // Immediately show the selected month's calendar grid while fetching
    // live data so month navigation arrows always feel responsive.
    unawaited(_refreshForMonth(userId, monthDate));
    return NutritionCalendarModel.skeleton(
      year: monthDate.year,
      month: monthDate.month,
      targets: auth.user?.nutritionTargets ?? const NutritionTargets(),
    );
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

  Future<void> _refreshForMonth(String? userId, DateTime monthDate) async {
    final auth = ref.read(authProvider);
    if (auth.status != AuthStatus.authenticated ||
        auth.user?.isProActive != true) {
      return;
    }
    try {
      final fresh = await _fetch(userId ?? auth.user?.id, monthDate);
      final currentMonth = ref.read(nutritionCalendarMonthProvider);
      if (currentMonth.year == monthDate.year &&
          currentMonth.month == monthDate.month) {
        state = AsyncValue.data(fresh);
      }
    } catch (_) {}
  }

  Future<void> silentRefresh() async {
    final auth = ref.read(authProvider);
    if (auth.status != AuthStatus.authenticated) return;
    final monthDate = ref.read(nutritionCalendarMonthProvider);
    await _refreshForMonth(auth.user?.id, monthDate);
  }

  Future<void> refresh() async {
    final monthDate = ref.read(nutritionCalendarMonthProvider);
    final auth = ref.read(authProvider);
    if (auth.status != AuthStatus.authenticated ||
        auth.user?.isProActive != true) {
      return;
    }
    try {
      final fresh = await _fetch(auth.user?.id, monthDate);
      final currentMonth = ref.read(nutritionCalendarMonthProvider);
      if (currentMonth.year == monthDate.year &&
          currentMonth.month == monthDate.month) {
        state = AsyncValue.data(fresh);
      }
    } catch (_) {
      if (!state.hasValue) {
        ref.invalidateSelf();
      }
    }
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
