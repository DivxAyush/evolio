enum TaskCategory {
  food('FOOD', 'Food'),
  dailyHabit('DAILY_HABIT', 'Daily Habit');

  const TaskCategory(this.apiValue, this.label);
  final String apiValue;
  final String label;

  static TaskCategory fromApi(String? value) {
    return value == 'FOOD' ? TaskCategory.food : TaskCategory.dailyHabit;
  }
}

class TaskNutrition {
  const TaskNutrition({
    this.calories,
    this.proteinGrams,
    this.carbsGrams,
    this.fatGrams,
    this.isEstimated = false,
    this.source = 'MANUAL',
  });

  final double? calories;
  final double? proteinGrams;
  final double? carbsGrams;
  final double? fatGrams;
  final bool isEstimated;
  final String source;

  bool get hasAnyValue =>
      calories != null ||
      proteinGrams != null ||
      carbsGrams != null ||
      fatGrams != null;

  factory TaskNutrition.fromJson(Map<String, dynamic> json) {
    return TaskNutrition(
      calories: (json['calories'] as num?)?.toDouble(),
      proteinGrams: (json['proteinGrams'] as num?)?.toDouble(),
      carbsGrams: (json['carbsGrams'] as num?)?.toDouble(),
      fatGrams: (json['fatGrams'] as num?)?.toDouble(),
      isEstimated: (json['isEstimated'] as bool?) ?? false,
      source: (json['source'] as String?) ?? 'MANUAL',
    );
  }

  Map<String, dynamic> toJson() => {
        if (calories != null) 'calories': calories,
        if (proteinGrams != null) 'proteinGrams': proteinGrams,
        if (carbsGrams != null) 'carbsGrams': carbsGrams,
        if (fatGrams != null) 'fatGrams': fatGrams,
        'isEstimated': isEstimated,
        'source': source,
      };
}

class TaskModel {
  const TaskModel({
    required this.id,
    required this.planId,
    required this.name,
    required this.tag,
    required this.description,
    required this.category,
    required this.reminderEnabled,
    this.reminderTime,
    this.mediaId,
    this.mediaContentPath,
    this.nutrition,
    this.effectiveFromDate,
    this.effectiveToDate,
    this.hasPendingEdit = false,
    this.pendingEffectiveFromDate,
  });

  final String id;
  final String planId;
  final String name;
  final String tag;
  final String description;
  final TaskCategory category;
  final bool reminderEnabled;
  final String? reminderTime;
  final String? mediaId;
  final String? mediaContentPath;
  final TaskNutrition? nutrition;
  final String? effectiveFromDate;
  final String? effectiveToDate;
  final bool hasPendingEdit;
  final String? pendingEffectiveFromDate;

  factory TaskModel.fromJson(Map<String, dynamic> json) {
    final nutritionRaw = json['nutrition'];
    return TaskModel(
      id: (json['id'] as String?) ?? (json['taskId'] as String?) ?? '',
      planId: (json['planId'] as String?) ?? '',
      name: (json['name'] as String?) ?? '',
      tag: (json['tag'] as String?) ?? '',
      description: (json['description'] as String?) ?? '',
      category: TaskCategory.fromApi(json['category'] as String?),
      reminderEnabled: (json['reminderEnabled'] as bool?) ?? false,
      reminderTime: json['reminderTime'] as String?,
      mediaId: json['mediaId'] as String?,
      mediaContentPath: json['mediaContentPath'] as String?,
      nutrition: nutritionRaw is Map<String, dynamic>
          ? TaskNutrition.fromJson(nutritionRaw)
          : null,
      effectiveFromDate: json['effectiveFromDate'] as String?,
      effectiveToDate: json['effectiveToDate'] as String?,
      hasPendingEdit: (json['hasPendingEdit'] as bool?) ?? false,
      pendingEffectiveFromDate: json['pendingEffectiveFromDate'] as String?,
    );
  }
}
