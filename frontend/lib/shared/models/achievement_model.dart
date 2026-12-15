import 'task_model.dart';

class AchievementSummary {
  const AchievementSummary({
    required this.achievedDays,
    required this.missedDays,
    required this.totalEvaluated,
    required this.successRate,
    required this.currentStreak,
    required this.bestStreak,
  });

  final int achievedDays;
  final int missedDays;
  final int totalEvaluated;
  final int successRate;
  final int currentStreak;
  final int bestStreak;

  static const empty = AchievementSummary(
    achievedDays: 0,
    missedDays: 0,
    totalEvaluated: 0,
    successRate: 0,
    currentStreak: 0,
    bestStreak: 0,
  );

  factory AchievementSummary.fromJson(Map<String, dynamic> json) {
    return AchievementSummary(
      achievedDays: (json['achievedDays'] as num?)?.toInt() ?? 0,
      missedDays: (json['missedDays'] as num?)?.toInt() ?? 0,
      totalEvaluated: (json['totalEvaluated'] as num?)?.toInt() ?? 0,
      successRate: (json['successRate'] as num?)?.toInt() ?? 0,
      currentStreak: (json['currentStreak'] as num?)?.toInt() ?? 0,
      bestStreak: (json['bestStreak'] as num?)?.toInt() ?? 0,
    );
  }
}

class AchievementCalendarDay {
  const AchievementCalendarDay({
    required this.localDate,
    required this.status,
    required this.isToday,
    required this.isFuture,
    required this.inPlanRange,
    required this.totalTasks,
    required this.completedTasks,
    required this.missedTasks,
  });

  final String localDate;
  final String status; // ACHIEVED, MISSED, NEUTRAL
  final bool isToday;
  final bool isFuture;
  final bool inPlanRange;
  final int totalTasks;
  final int completedTasks;
  final int missedTasks;

  int get dayNumber {
    final parts = localDate.split('-');
    return parts.length == 3 ? (int.tryParse(parts[2]) ?? 1) : 1;
  }

  factory AchievementCalendarDay.fromJson(Map<String, dynamic> json) {
    return AchievementCalendarDay(
      localDate: (json['localDate'] as String?) ?? '',
      status: (json['status'] as String?) ?? 'NEUTRAL',
      isToday: (json['isToday'] as bool?) ?? false,
      isFuture: (json['isFuture'] as bool?) ?? false,
      inPlanRange: (json['inPlanRange'] as bool?) ?? false,
      totalTasks: (json['totalTasks'] as num?)?.toInt() ?? 0,
      completedTasks: (json['completedTasks'] as num?)?.toInt() ?? 0,
      missedTasks: (json['missedTasks'] as num?)?.toInt() ?? 0,
    );
  }
}

class AchievementCalendarModel {
  const AchievementCalendarModel({
    required this.year,
    required this.month,
    required this.summary,
    required this.days,
    this.planId,
    this.planName,
  });

  final String? planId;
  final String? planName;
  final int year;
  final int month;
  final AchievementSummary summary;
  final List<AchievementCalendarDay> days;

  factory AchievementCalendarModel.fromJson(Map<String, dynamic> json) {
    final planRaw = json['plan'] as Map<String, dynamic>?;
    final summaryRaw = json['summary'] as Map<String, dynamic>?;
    final daysRaw = (json['days'] as List?) ?? [];

    return AchievementCalendarModel(
      planId: planRaw?['id'] as String?,
      planName: planRaw?['name'] as String?,
      year: (json['year'] as num?)?.toInt() ?? DateTime.now().year,
      month: (json['month'] as num?)?.toInt() ?? DateTime.now().month,
      summary: summaryRaw != null
          ? AchievementSummary.fromJson(summaryRaw)
          : AchievementSummary.empty,
      days: daysRaw
          .whereType<Map<String, dynamic>>()
          .map(AchievementCalendarDay.fromJson)
          .toList(),
    );
  }
}

class AchievementHistoricalTask {
  const AchievementHistoricalTask({
    required this.taskId,
    required this.name,
    required this.tag,
    required this.description,
    required this.category,
    required this.isCompleted,
    this.mediaContentPath,
  });

  final String taskId;
  final String name;
  final String tag;
  final String description;
  final TaskCategory category;
  final bool isCompleted;
  final String? mediaContentPath;

  factory AchievementHistoricalTask.fromJson(Map<String, dynamic> json) {
    return AchievementHistoricalTask(
      taskId: (json['taskId'] as String?) ?? '',
      name: (json['name'] as String?) ?? '',
      tag: (json['tag'] as String?) ?? '',
      description: (json['description'] as String?) ?? '',
      category: TaskCategory.fromApi(json['category'] as String?),
      isCompleted: (json['isCompleted'] as bool?) ?? false,
      mediaContentPath: json['mediaContentPath'] as String?,
    );
  }
}

class AchievementDayDetails {
  const AchievementDayDetails({
    required this.localDate,
    required this.planName,
    required this.isFinalized,
    required this.status,
    required this.totalTasks,
    required this.completedTasks,
    required this.missedTasks,
    required this.foodTasks,
    required this.habitTasks,
  });

  final String localDate;
  final String planName;
  final bool isFinalized;
  final String status;
  final int totalTasks;
  final int completedTasks;
  final int missedTasks;
  final List<AchievementHistoricalTask> foodTasks;
  final List<AchievementHistoricalTask> habitTasks;

  factory AchievementDayDetails.fromJson(Map<String, dynamic> json) {
    final planRaw = json['plan'] as Map<String, dynamic>?;
    final foodRaw = (json['foodTasks'] as List?) ?? [];
    final habitRaw = (json['habitTasks'] as List?) ?? [];
    return AchievementDayDetails(
      localDate: (json['localDate'] as String?) ?? '',
      planName: (planRaw?['name'] as String?) ?? '',
      isFinalized: (json['isFinalized'] as bool?) ?? false,
      status: (json['status'] as String?) ?? 'NEUTRAL',
      totalTasks: (json['totalTasks'] as num?)?.toInt() ?? 0,
      completedTasks: (json['completedTasks'] as num?)?.toInt() ?? 0,
      missedTasks: (json['missedTasks'] as num?)?.toInt() ?? 0,
      foodTasks: foodRaw
          .whereType<Map<String, dynamic>>()
          .map(AchievementHistoricalTask.fromJson)
          .toList(),
      habitTasks: habitRaw
          .whereType<Map<String, dynamic>>()
          .map(AchievementHistoricalTask.fromJson)
          .toList(),
    );
  }
}
