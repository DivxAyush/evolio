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

final nutritionTodayProvider =
    FutureProvider<NutritionDailyView>((ref) async {
  final auth = ref.watch(authProvider);
  if (auth.status != AuthStatus.authenticated) {
    return const NutritionDailyView(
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
  }
  final data = await ref.read(dioClientProvider).get('/nutrition/today');
  return NutritionDailyView.fromJson(data);
});

final nutritionDayDetailsProvider =
    FutureProvider.family<NutritionDailyView, String>((ref, date) async {
  final data = await ref.read(dioClientProvider).get(
        '/nutrition/today',
        queryParameters: {'date': date},
      );
  return NutritionDailyView.fromJson(data);
});

final nutritionCalendarProvider =
    FutureProvider<NutritionCalendarModel>((ref) async {
  final auth = ref.watch(authProvider);
  if (auth.status != AuthStatus.authenticated) {
    final now = DateTime.now();
    return NutritionCalendarModel(
      year: now.year,
      month: now.month,
      todayLocalDate: '',
      targets: const NutritionTargets(),
      days: const [],
    );
  }
  final monthDate = ref.watch(nutritionCalendarMonthProvider);
  final data = await ref.read(dioClientProvider).get(
    '/nutrition/calendar',
    queryParameters: {
      'year': monthDate.year,
      'month': monthDate.month,
    },
  );
  return NutritionCalendarModel.fromJson(data);
});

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
    _invalidateAll(localDate);
    return log;
  }

  Future<void> deleteFoodLog(String logId, {String? localDate}) async {
    await _ref.read(dioClientProvider).delete('/nutrition/logs/$logId');
    _invalidateAll(localDate);
  }

  void _invalidateAll(String? date) {
    _ref.invalidate(nutritionTodayProvider);
    _ref.invalidate(nutritionCalendarProvider);
    _ref.invalidate(todayTasksProvider);
    if (date != null && date.isNotEmpty) {
      _ref.invalidate(nutritionDayDetailsProvider(date));
    }
  }
}
