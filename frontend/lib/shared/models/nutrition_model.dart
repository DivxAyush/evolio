import 'user_model.dart';

class MacroTotals {
  const MacroTotals({
    this.calories = 0,
    this.proteinGrams = 0,
    this.carbsGrams = 0,
    this.fatGrams = 0,
  });

  final int calories;
  final double proteinGrams;
  final double carbsGrams;
  final double fatGrams;

  factory MacroTotals.fromJson(Map<String, dynamic> json) {
    return MacroTotals(
      calories: (json['calories'] as num?)?.toInt() ?? 0,
      proteinGrams: (json['proteinGrams'] as num?)?.toDouble() ?? 0,
      carbsGrams: (json['carbsGrams'] as num?)?.toDouble() ?? 0,
      fatGrams: (json['fatGrams'] as num?)?.toDouble() ?? 0,
    );
  }
}

class NutritionTaskEntry {
  const NutritionTaskEntry({
    required this.taskId,
    required this.name,
    required this.tag,
    required this.calories,
    required this.proteinGrams,
    required this.carbsGrams,
    required this.fatGrams,
    this.mediaContentPath,
  });

  final String taskId;
  final String name;
  final String tag;
  final int calories;
  final double proteinGrams;
  final double carbsGrams;
  final double fatGrams;
  final String? mediaContentPath;

  factory NutritionTaskEntry.fromJson(Map<String, dynamic> json) {
    return NutritionTaskEntry(
      taskId: (json['taskId'] as String?) ?? '',
      name: (json['name'] as String?) ?? '',
      tag: (json['tag'] as String?) ?? '',
      calories: (json['calories'] as num?)?.toInt() ?? 0,
      proteinGrams: (json['proteinGrams'] as num?)?.toDouble() ?? 0,
      carbsGrams: (json['carbsGrams'] as num?)?.toDouble() ?? 0,
      fatGrams: (json['fatGrams'] as num?)?.toDouble() ?? 0,
      mediaContentPath: json['mediaContentPath'] as String?,
    );
  }
}

class FoodLogEntry {
  const FoodLogEntry({
    required this.id,
    required this.localDate,
    required this.name,
    required this.notes,
    required this.calories,
    required this.proteinGrams,
    required this.carbsGrams,
    required this.fatGrams,
    required this.source,
    this.mediaContentPath,
  });

  final String id;
  final String localDate;
  final String name;
  final String notes;
  final int calories;
  final double proteinGrams;
  final double carbsGrams;
  final double fatGrams;
  final String source;
  final String? mediaContentPath;

  factory FoodLogEntry.fromJson(Map<String, dynamic> json) {
    return FoodLogEntry(
      id: (json['id'] as String?) ?? '',
      localDate: (json['localDate'] as String?) ?? '',
      name: (json['name'] as String?) ?? '',
      notes: (json['notes'] as String?) ?? '',
      calories: (json['calories'] as num?)?.toInt() ?? 0,
      proteinGrams: (json['proteinGrams'] as num?)?.toDouble() ?? 0,
      carbsGrams: (json['carbsGrams'] as num?)?.toDouble() ?? 0,
      fatGrams: (json['fatGrams'] as num?)?.toDouble() ?? 0,
      source: (json['source'] as String?) ?? 'MANUAL',
      mediaContentPath: json['mediaContentPath'] as String?,
    );
  }
}

class NutritionDailyView {
  const NutritionDailyView({
    required this.localDate,
    required this.todayLocalDate,
    required this.isToday,
    required this.targets,
    required this.totals,
    required this.taskTotals,
    required this.taskItems,
    required this.extraTotals,
    required this.extraItems,
  });

  final String localDate;
  final String todayLocalDate;
  final bool isToday;
  final NutritionTargets targets;
  final MacroTotals totals;
  final MacroTotals taskTotals;
  final List<NutritionTaskEntry> taskItems;
  final MacroTotals extraTotals;
  final List<FoodLogEntry> extraItems;

  factory NutritionDailyView.fromJson(Map<String, dynamic> json) {
    final targetsRaw = json['targets'];
    final totalsRaw = json['totals'];
    final fromTasksRaw = json['fromTasks'] as Map<String, dynamic>? ?? {};
    final extraLogsRaw = json['extraLogs'] as Map<String, dynamic>? ?? {};

    final rawTaskItems = (fromTasksRaw['items'] as List?) ?? [];
    final rawExtraItems = (extraLogsRaw['items'] as List?) ?? [];

    return NutritionDailyView(
      localDate: (json['localDate'] as String?) ?? '',
      todayLocalDate: (json['todayLocalDate'] as String?) ?? '',
      isToday: (json['isToday'] as bool?) ?? true,
      targets: targetsRaw is Map<String, dynamic>
          ? NutritionTargets.fromJson(targetsRaw)
          : const NutritionTargets(),
      totals: totalsRaw is Map<String, dynamic>
          ? MacroTotals.fromJson(totalsRaw)
          : const MacroTotals(),
      taskTotals: MacroTotals.fromJson(fromTasksRaw),
      taskItems: rawTaskItems
          .whereType<Map<String, dynamic>>()
          .map(NutritionTaskEntry.fromJson)
          .toList(),
      extraTotals: MacroTotals.fromJson(extraLogsRaw),
      extraItems: rawExtraItems
          .whereType<Map<String, dynamic>>()
          .map(FoodLogEntry.fromJson)
          .toList(),
    );
  }
}

class NutritionCalendarDay {
  const NutritionCalendarDay({
    required this.localDate,
    required this.isToday,
    required this.isFuture,
    required this.calories,
    required this.proteinGrams,
    required this.carbsGrams,
    required this.fatGrams,
    required this.foodTaskCount,
    required this.extraLogCount,
    required this.hasIntake,
  });

  final String localDate;
  final bool isToday;
  final bool isFuture;
  final int calories;
  final double proteinGrams;
  final double carbsGrams;
  final double fatGrams;
  final int foodTaskCount;
  final int extraLogCount;
  final bool hasIntake;

  int get dayNumber {
    final parts = localDate.split('-');
    return parts.length == 3 ? (int.tryParse(parts[2]) ?? 1) : 1;
  }

  factory NutritionCalendarDay.fromJson(Map<String, dynamic> json) {
    return NutritionCalendarDay(
      localDate: (json['localDate'] as String?) ?? '',
      isToday: (json['isToday'] as bool?) ?? false,
      isFuture: (json['isFuture'] as bool?) ?? false,
      calories: (json['calories'] as num?)?.toInt() ?? 0,
      proteinGrams: (json['proteinGrams'] as num?)?.toDouble() ?? 0,
      carbsGrams: (json['carbsGrams'] as num?)?.toDouble() ?? 0,
      fatGrams: (json['fatGrams'] as num?)?.toDouble() ?? 0,
      foodTaskCount: (json['foodTaskCount'] as num?)?.toInt() ?? 0,
      extraLogCount: (json['extraLogCount'] as num?)?.toInt() ?? 0,
      hasIntake: (json['hasIntake'] as bool?) ?? false,
    );
  }
}

class NutritionCalendarModel {
  const NutritionCalendarModel({
    required this.year,
    required this.month,
    required this.todayLocalDate,
    required this.targets,
    required this.days,
    this.isPlaceholder = false,
  });

  final int year;
  final int month;
  final String todayLocalDate;
  final NutritionTargets targets;
  final List<NutritionCalendarDay> days;
  final bool isPlaceholder;

  factory NutritionCalendarModel.skeleton({
    required int year,
    required int month,
    NutritionTargets targets = const NutritionTargets(),
  }) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    String fmt(DateTime d) =>
        '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

    final daysInMonth = DateTime(year, month + 1, 0).day;
    final days = List<NutritionCalendarDay>.generate(daysInMonth, (i) {
      final date = DateTime(year, month, i + 1);
      return NutritionCalendarDay(
        localDate: fmt(date),
        isToday: date == today,
        isFuture: date.isAfter(today),
        calories: 0,
        proteinGrams: 0,
        carbsGrams: 0,
        fatGrams: 0,
        foodTaskCount: 0,
        extraLogCount: 0,
        hasIntake: false,
      );
    });

    return NutritionCalendarModel(
      year: year,
      month: month,
      todayLocalDate: fmt(today),
      targets: targets,
      days: days,
      isPlaceholder: true,
    );
  }

  factory NutritionCalendarModel.fromJson(Map<String, dynamic> json) {
    final targetsRaw = json['targets'];
    final daysRaw = (json['days'] as List?) ?? [];
    return NutritionCalendarModel(
      year: (json['year'] as num?)?.toInt() ?? DateTime.now().year,
      month: (json['month'] as num?)?.toInt() ?? DateTime.now().month,
      todayLocalDate: (json['todayLocalDate'] as String?) ?? '',
      targets: targetsRaw is Map<String, dynamic>
          ? NutritionTargets.fromJson(targetsRaw)
          : const NutritionTargets(),
      days: daysRaw
          .whereType<Map<String, dynamic>>()
          .map(NutritionCalendarDay.fromJson)
          .toList(),
    );
  }
}
